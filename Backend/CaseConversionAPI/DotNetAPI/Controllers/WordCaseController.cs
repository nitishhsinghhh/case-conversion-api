
/**************************************************************************************************
 * File         : WordCaseController.cs
 *
 * Copyright    : (c) 2016–2026 Nitish Singh. All rights reserved.
 * License      : Licensed under the Apache License, Version 2.0 (the "License");
 *
 * Description  : REST API controllers exposing authentication and high-performance string
 *                case conversion operations. Integrates native C++ execution with
 *                managed ASP.NET Core infrastructure.
 *
 * Author       : Nitish Singh
 *
 * Revision History:
 * ------------------------------------------------------------------------------------------------
 * Version     Date           Description
 * ------------------------------------------------------------------------------------------------
 * 1.0         2026-04-11     Initial implementation.
 * 1.1         2026-04-19     Added parallel batch conversion.
 * 1.2         2026-04-20     Consolidated routing and validation.
 * 1.3         2026-12-15     Removed duplicate validation, improved cancellation handling,
 *                            standardized error responses and batch payload validation.
 **************************************************************************************************/

using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.Diagnostics;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

using StringConversionAPI.Models;
using StringConversionAPI.Services;

namespace StringConversionAPI.Controllers
{
    /// <summary>
    /// Represents the authentication request payload.
    /// </summary>
    /// <param name="Username">Username supplied by the client.</param>
    /// <param name="Password">Password supplied by the client.</param>
    public sealed record LoginRequest(
        string Username,
        string Password);

    /// <summary>
    /// Defines the request payload for batch string conversion.
    /// </summary>
    public sealed class BatchRequest
    {
        /// <summary>
        /// Gets or sets the collection of strings to process.
        /// </summary>
        public IEnumerable<string> Texts { get; set; } =
            new List<string>();

        /// <summary>
        /// Gets or sets the conversion algorithm identifier.
        /// </summary>
        public int Choice { get; set; }
    }

    /// <summary>
    /// Exposes authentication endpoints.
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [Produces("application/json")]
    public sealed class AuthController : ControllerBase
    {
        private readonly ITokenService _tokenService;

        /// <summary>
        /// Initializes the authentication controller.
        /// </summary>
        public AuthController(ITokenService tokenService)
        {
            _tokenService = tokenService
                ?? throw new ArgumentNullException(nameof(tokenService));
        }

        /// <summary>
        /// Validates credentials and generates a bearer token.
        /// </summary>
        [HttpPost("login")]
        [ProducesResponseType(StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status401Unauthorized)]
        public IActionResult Login([FromBody] LoginRequest request)
        {
            if (request is null)
            {
                return BadRequest(new
                {
                    code = "INVALID_REQUEST",
                    message = "Login request cannot be null."
                });
            }

            // Development-only credentials.
            // Replace with a secure identity provider before production.
            if (request.Username == "admin" &&
                request.Password == "password")
            {
                string token = _tokenService.GenerateToken(
                    request.Username,
                    new[] { "Admin", "User" });

                return Ok(new { Token = token });
            }

            return Unauthorized(new
            {
                code = "INVALID_CREDENTIALS",
                message = "Invalid authentication credentials supplied."
            });
        }
    }

    /// <summary>
    /// Exposes endpoints for native C++ string conversion.
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [AllowAnonymous]
    [Produces("application/json")]
    public sealed class WordCaseController : ControllerBase
    {
        #region Constants

        private const long MaxPayloadBytes = 5L * 1024 * 1024;

        private const int MinimumChoice = 1;

        private const int MaximumChoice = 13;

        private const string NativeOverflowError =
            "ERROR_BUFFER_OVERFLOW_LIMIT_5MB";

        private const string NativeInvalidChoiceError =
            "ERROR_INVALID_CONVERSION_CHOICE";

        private const string NativeNegativeChoiceError =
            "ERROR_NEGATIVE_CONVERSION_CHOICE";

        #endregion

        #region Dependencies

        private readonly ProcessStringService _service;

        #endregion

        #region Constructor

        /// <summary>
        /// Initializes the word conversion controller.
        /// </summary>
        public WordCaseController(ProcessStringService service)
        {
            _service = service
                ?? throw new ArgumentNullException(nameof(service));
        }

        #endregion

        #region Single Conversion

        /// <summary>
        /// Converts a single text payload using the native C++ engine.
        /// </summary>
        [HttpPost("convert")]
        [ProducesResponseType(typeof(ConvertResponse), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status413PayloadTooLarge)]
        [ProducesResponseType(StatusCodes.Status500InternalServerError)]
        [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
        public IActionResult Convert([FromBody] ConvertRequest request)
        {
            if (request is null)
            {
                return BadRequest(new
                {
                    code = "INVALID_REQUEST",
                    message = "Conversion request cannot be null."
                });
            }

            IActionResult? validationError = ValidateChoice(
                request.Choice);

            if (validationError is not null)
            {
                return validationError;
            }

            if (string.IsNullOrWhiteSpace(request.Text))
            {
                return CreateValidationProblem(
                    nameof(request.Text),
                    "Text is required and cannot contain only whitespace.");
            }

            int byteCount = Encoding.UTF8.GetByteCount(request.Text);

            if (byteCount > MaxPayloadBytes)
            {
                return CreatePayloadTooLargeResponse(
                    "Text exceeds the 5 MiB native input limit.");
            }

            IActionResult? modelValidationError =
                ValidateModel(request);

            if (modelValidationError is not null)
            {
                return modelValidationError;
            }

            try
            {
                string result = _service.Convert(
                    request.Text,
                    request.Choice);

                return MapNativeResult(
                    request.Text,
                    request.Choice,
                    result);
            }
            catch (NativeCircuitOpenException exception)
            {
                return CreateCircuitOpenResponse(exception);
            }
            catch (Exception exception)
                when (exception is not OperationCanceledException)
            {
                Debug.WriteLine(
                    $"Unexpected conversion pipeline error: {exception}");

                return StatusCode(
                    StatusCodes.Status500InternalServerError,
                    new
                    {
                        code = "CONVERSION_PIPELINE_ERROR",
                        message =
                            "An unexpected error interrupted conversion processing."
                    });
            }
        }

        #endregion

        #region Batch Conversion

        /// <summary>
        /// Converts multiple strings using parallel native execution.
        /// Preserves the original input ordering.
        /// </summary>
        [HttpPost("convert-batch")]
        [ProducesResponseType(typeof(IEnumerable<string>), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status413PayloadTooLarge)]
        [ProducesResponseType(StatusCodes.Status500InternalServerError)]
        [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
        public async Task<IActionResult> ConvertBatchAsync(
            [FromBody] BatchRequest request,
            CancellationToken cancellationToken)
        {
            if (request is null)
            {
                return BadRequest(new
                {
                    code = "INVALID_REQUEST",
                    message = "Batch request cannot be null."
                });
            }

            IActionResult? validationError = ValidateChoice(
                request.Choice);

            if (validationError is not null)
            {
                return validationError;
            }

            if (request.Texts is null)
            {
                return BadRequest(new
                {
                    code = "INVALID_BATCH",
                    message = "Batch text collection cannot be null."
                });
            }

            // Materialize the collection once.
            // This prevents repeated enumeration of deferred sequences.
            List<string> batchTexts = request.Texts.ToList();

            if (batchTexts.Count == 0)
            {
                return BadRequest(new
                {
                    code = "EMPTY_BATCH",
                    message = "At least one text item is required."
                });
            }

            long totalBytes = 0;

            for (int index = 0; index < batchTexts.Count; index++)
            {
                cancellationToken.ThrowIfCancellationRequested();

                string? text = batchTexts[index];

                if (string.IsNullOrWhiteSpace(text))
                {
                    return CreateValidationProblem(
                        $"{nameof(request.Texts)}[{index}]",
                        "Batch text is required and cannot contain only whitespace.");
                }

                totalBytes += Encoding.UTF8.GetByteCount(text);

                if (totalBytes > MaxPayloadBytes)
                {
                    return CreatePayloadTooLargeResponse(
                        "The cumulative batch payload exceeds the 5 MiB limit.");
                }
            }

            IActionResult? modelValidationError =
                ValidateModel(request);

            if (modelValidationError is not null)
            {
                return modelValidationError;
            }

            try
            {
                cancellationToken.ThrowIfCancellationRequested();

                // WaitAsync cancels the HTTP request's wait.
                // The underlying native batch operation requires its own
                // CancellationToken support for cooperative cancellation.
                IEnumerable<string> results =
                    await _service.ConvertBatchAsync(
                        batchTexts,
                        request.Choice)
                    .WaitAsync(cancellationToken);

                return Ok(results);
            }
            catch (ArgumentException exception)
            {
                return BadRequest(new
                {
                    code = "INVALID_BATCH",
                    message = exception.Message
                });
            }
            catch (NativeCircuitOpenException exception)
            {
                return CreateCircuitOpenResponse(exception);
            }
            catch (Exception exception)
                when (exception is not OperationCanceledException)
            {
                Debug.WriteLine(
                    $"Unexpected batch conversion pipeline error: {exception}");

                return StatusCode(
                    StatusCodes.Status500InternalServerError,
                    new
                    {
                        code = "BATCH_CONVERSION_ERROR",
                        message =
                            "An unexpected error interrupted batch processing."
                    });
            }
        }

        #endregion

        #region Validation Helpers

        /// <summary>
        /// Validates the conversion algorithm identifier.
        /// </summary>
        private IActionResult? ValidateChoice(int choice)
        {
            if (choice < MinimumChoice || choice > MaximumChoice)
            {
                return BadRequest(new
                {
                    code = "INVALID_CHOICE",
                    message =
                        $"Choice must be an integer between " +
                        $"{MinimumChoice} and {MaximumChoice}."
                });
            }

            return null;
        }

        /// <summary>
        /// Executes data annotation validation.
        /// </summary>
        private IActionResult? ValidateModel(object model)
        {
            var validationResults = new List<ValidationResult>();

            bool isValid = Validator.TryValidateObject(
                model,
                new ValidationContext(model),
                validationResults,
                validateAllProperties: true);

            if (isValid)
            {
                return null;
            }

            Dictionary<string, string[]> errors = validationResults
                .GroupBy(
                    result =>
                        result.MemberNames.FirstOrDefault() ?? "request")
                .ToDictionary(
                    group => group.Key,
                    group => group
                        .Select(
                            result =>
                                result.ErrorMessage ?? "Invalid value.")
                        .ToArray());

            return ValidationProblem(
                new ValidationProblemDetails(errors)
                {
                    Status = StatusCodes.Status400BadRequest,
                    Title = "One or more request fields are invalid."
                });
        }

        /// <summary>
        /// Creates a standardized validation response.
        /// </summary>
        private IActionResult CreateValidationProblem(
            string field,
            string message)
        {
            return ValidationProblem(
                new ValidationProblemDetails(
                    new Dictionary<string, string[]>
                    {
                        [field] = new[] { message }
                    })
                {
                    Status = StatusCodes.Status400BadRequest,
                    Title = "One or more request fields are invalid."
                });
        }

        #endregion

        #region Native Result Mapping

        /// <summary>
        /// Maps native processing results to HTTP responses.
        /// </summary>
        private IActionResult MapNativeResult(
            string input,
            int choice,
            string result)
        {
            if (string.Equals(
                result,
                NativeOverflowError,
                StringComparison.Ordinal))
            {
                return CreatePayloadTooLargeResponse(
                    "Text exceeds the 5 MiB native input limit.");
            }

            if (string.Equals(
                    result,
                    NativeInvalidChoiceError,
                    StringComparison.Ordinal) ||
                string.Equals(
                    result,
                    NativeNegativeChoiceError,
                    StringComparison.Ordinal))
            {
                return BadRequest(new
                {
                    code = "INVALID_CHOICE",
                    message = "The native engine rejected the conversion choice."
                });
            }

            if (result is
                "ERROR_NULL_INPUT" or
                "ERROR_ENGINE_RETURNED_NULL" or
                "ERROR_INTERNAL_EXCEPTION" or
                "FATAL_ALLOCATION_FAILURE")
            {
                return StatusCode(
                    StatusCodes.Status500InternalServerError,
                    new
                    {
                        code = "NATIVE_PROCESSING_ERROR",
                        message =
                            "The native conversion engine could not process the request."
                    });
            }

            return Ok(new ConvertResponse
            {
                Input = input,
                Choice = choice,
                ConvertedText = result ?? string.Empty
            });
        }

        #endregion

        #region Error Responses

        /// <summary>
        /// Creates a standardized payload-too-large response.
        /// </summary>
        private IActionResult CreatePayloadTooLargeResponse(
            string message)
        {
            return StatusCode(
                StatusCodes.Status413PayloadTooLarge,
                new
                {
                    code = "PAYLOAD_TOO_LARGE",
                    message
                });
        }

        /// <summary>
        /// Creates a standardized native circuit-breaker response.
        /// </summary>
        private IActionResult CreateCircuitOpenResponse(
            NativeCircuitOpenException exception)
        {
            int retryAfterSeconds = Math.Max(
                1,
                (int)Math.Ceiling(
                    exception.RetryAfter.TotalSeconds));

            Response.Headers.RetryAfter =
                retryAfterSeconds.ToString();

            return StatusCode(
                StatusCodes.Status503ServiceUnavailable,
                new ProblemDetails
                {
                    Status = StatusCodes.Status503ServiceUnavailable,
                    Title = "Native Service Unavailable",
                    Detail = exception.Message,
                    Instance = HttpContext.Request.Path,
                    Extensions =
                    {
                        ["retryAfterSeconds"] = retryAfterSeconds
                    }
                });
        }

        #endregion
    }
}
