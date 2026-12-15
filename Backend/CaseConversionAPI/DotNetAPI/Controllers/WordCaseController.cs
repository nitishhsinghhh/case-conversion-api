/**************************************************************************************************
 * File         : WordCaseController.cs
 *
 * Copyright    : (c) 2016–2026 Nitish Singh. All rights reserved.
 * License      : Licensed under the Apache License, Version 2.0 (the "License");
 *                you may not use this file except in compliance with the License.
 *                You may obtain a copy of the License at
 *
 *                http://www.apache.org/licenses/LICENSE-2.0
 *
 *                Unless required by applicable law or agreed to in writing, software
 *                distributed under the License is distributed on an "AS IS" BASIS,
 *                WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 *                See the License for the specific language governing permissions and
 *                limitations under the License.
 *
 * Description  : REST API controllers exposing authentication and high-performance string 
 *                case conversion operations. Integrates unmanaged execution architectures 
 *                with managed .NET infrastructure components.
 *
 * Author       : Nitish Singh <me.singhnitish@yandex.com>
 *
 * Revision History:
 * ------------------------------------------------------------------------------------------------
 * Version     Date           Author           Description
 * ------------------------------------------------------------------------------------------------
 * 1.0         2026-04-11     Nitish Singh     Initial implementation of web API controllers.
 * 1.1         2026-04-19     Nitish Singh     Engineered parallel batch endpoint utilizing async
 *                                             orchestration designed for Apple M2 core topologies.
 * 1.2         2026-04-20     Nitish Singh     Consolidated routing structures, resolved compilation 
 *                                             failures CS0111 and CS0117, and pruned dead execution 
 *                                             branches.
 **************************************************************************************************/

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.ComponentModel.DataAnnotations;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using StringConversionAPI.Models;
using StringConversionAPI.Services;

namespace StringConversionAPI.Controllers
{
    /// <summary>
    /// Represents the request payload utilized during identity validation.
    /// </summary>
    /// <param name="Username">The identity username claim string value.</param>
    /// <param name="Password">The plain-text authentication matching credential.</param>
    public sealed record LoginRequest(string Username, string Password);

    /// <summary>
    /// Defines data parameters expected for incoming parallel array processing requests.
    /// </summary>
    public sealed class BatchRequest
    {
        /// <summary>
        /// Gets or sets the collection of individual text items to process concurrently.
        /// </summary>
        public IEnumerable<string> Texts { get; set; } = new List<string>();

        /// <summary>
        /// Gets or sets the transformation routine routine index matching unmanaged engine structures.
        /// </summary>
        public int Choice { get; set; }

    }

    /// <summary>
    /// Exposes authentication routes used to provision tokens verifying outbound client identities.
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [Produces("application/json")]
    public sealed class AuthController : ControllerBase
    {
        private readonly ITokenService _tokenService;

        /// <summary>
        /// Initializes a new instance of the <see cref="AuthController"/> class.
        /// </summary>
        /// <param name="tokenService">The identity token handling service instance.</param>
        public AuthController(ITokenService tokenService)
        {
            _tokenService = tokenService ?? throw new ArgumentNullException(nameof(tokenService));
        }

        /// <summary>
        /// Validates authorization metadata and generates an identity context bearer string.
        /// </summary>
        /// <param name="request">The target identity request payload.</param>
        /// <returns>An <see cref="IActionResult"/> containing a validated token block or unauthorized markers.</returns>
        [HttpPost("login")]
        [ProducesResponseType(StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status401Unauthorized)]
        public IActionResult Login([FromBody] LoginRequest request)
        {
            if (request == null)
            {
                return BadRequest(new { Message = "The login payload structure cannot be parsed as a valid model." });
            }

            // Standard credential screening setup for base-line operational testing
            if (request.Username == "admin" && request.Password == "password")
            {
                string token = _tokenService.GenerateToken(request.Username, new[] { "Admin", "User" });
                return Ok(new { Token = token });
            }

            return Unauthorized(new { Message = "Invalid authentication credentials supplied." });
        }
    }

    /// <summary>
    /// Exposes entry boundaries for handling unmanaged string mutation pipelines.
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [AllowAnonymous]
    [Produces("application/json")]
    public sealed class WordCaseController : ControllerBase
    {
        private readonly ProcessStringService _service;

        /// <summary>
        /// Initializes a new instance of the <see cref="WordCaseController"/> class.
        /// </summary>
        /// <param name="service">The business service broker handling platform interop layers.</param>
        public WordCaseController(ProcessStringService service)
        {
            _service = service ?? throw new ArgumentNullException(nameof(service));
        }

        /// <summary>
        /// Transforms a single input sequence through synchronous unmanaged compilation frames.
        /// </summary>
        /// <param name="request">The data structure containing the text string and strategy identifier.</param>
        /// <returns>A structured response carrying the mutation payload.</returns>
        [HttpPost("convert")]
        [ProducesResponseType(typeof(ConvertResponse), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status500InternalServerError)]
        public IActionResult Convert([FromBody] ConvertRequest request)
        {
            if (request == null)
            {
                return BadRequest("The incoming conversion request structural instance cannot be null.");
            }

            if (string.IsNullOrWhiteSpace(request.Text))
            {
                return ValidationProblem(
                    new ValidationProblemDetails(
                        new Dictionary<string, string[]>
                        {
                            [nameof(request.Text)] =
                                new[] { "Text is required and cannot contain only whitespace." }
                        })
                    {
                        Status = StatusCodes.Status400BadRequest,
                        Title = "One or more request fields are invalid."
                    });
            }

            if (request.Choice < 1 || request.Choice > 13)
            {
                return BadRequest(new
                {
                    code = "INVALID_CHOICE",
                    message = "Choice must be an integer between 1 and 13."
                });
            }

            if (Encoding.UTF8.GetByteCount(request.Text) > 5 * 1024 * 1024)
            {
                return StatusCode(
                    StatusCodes.Status413PayloadTooLarge,
                    new
                    {
                        code = "PAYLOAD_TOO_LARGE",
                        message = "Text exceeds the 5 MiB native input limit."
                    });
            }

            var validationResults = new List<ValidationResult>();
            if (!Validator.TryValidateObject(
                    request,
                    new ValidationContext(request),
                    validationResults,
                    validateAllProperties: true))
            {
                var errors = validationResults
                    .GroupBy(result => result.MemberNames.FirstOrDefault() ?? "request")
                    .ToDictionary(
                        group => group.Key,
                        group => group.Select(result => result.ErrorMessage ?? "Invalid value.")
                            .ToArray());

                if (request.Text != null &&
                    Encoding.UTF8.GetByteCount(request.Text) > 5 * 1024 * 1024)
                {
                    return StatusCode(
                        StatusCodes.Status413PayloadTooLarge,
                        new
                        {
                            code = "PAYLOAD_TOO_LARGE",
                            message = "Text exceeds the 5 MiB native input limit."
                        });
                }

                return ValidationProblem(
                    new ValidationProblemDetails(errors)
                    {
                        Status = StatusCodes.Status400BadRequest,
                        Title = "One or more request fields are invalid."
                    });
            }

            try
            {
                // Process across the unmanaged barrier interface routine
                string result = _service.Convert(request.Text!, request.Choice);

                if (string.Equals(result, "ERROR_BUFFER_OVERFLOW_LIMIT_5MB", StringComparison.Ordinal))
                {
                    return StatusCode(
                        StatusCodes.Status413PayloadTooLarge,
                        new
                        {
                            code = "PAYLOAD_TOO_LARGE",
                            message = "Text exceeds the 5 MiB native input limit."
                        });
                }

                if (string.Equals(result, "ERROR_INVALID_CONVERSION_CHOICE", StringComparison.Ordinal) ||
                    string.Equals(result, "ERROR_NEGATIVE_CONVERSION_CHOICE", StringComparison.Ordinal))
                {
                    return BadRequest(new
                    {
                        code = "INVALID_CHOICE",
                        message = "Choice must be an integer between 1 and 13."
                    });
                }

                if (result is "ERROR_NULL_INPUT" or "ERROR_ENGINE_RETURNED_NULL" or
                    "ERROR_INTERNAL_EXCEPTION" or "FATAL_ALLOCATION_FAILURE")
                {
                    return StatusCode(
                        StatusCodes.Status500InternalServerError,
                        new
                        {
                            code = "NATIVE_PROCESSING_ERROR",
                            message = "The native conversion engine could not process the request."
                        });
                }

                return Ok(new ConvertResponse
                {
                    Input = request.Text,
                    Choice = request.Choice,
                    ConvertedText = result ?? string.Empty
                });
            }
            catch (NativeCircuitOpenException ex)
            {
                Response.Headers.RetryAfter =
                    Math.Max(1, (int)Math.Ceiling(ex.RetryAfter.TotalSeconds)).ToString();
                return StatusCode(
                    StatusCodes.Status503ServiceUnavailable,
                    new ProblemDetails
                    {
                        Status = StatusCodes.Status503ServiceUnavailable,
                        Title = "Native Service Unavailable",
                        Detail = ex.Message,
                        Instance = HttpContext.Request.Path,
                        Extensions =
                        {
                            ["retryAfterSeconds"] =
                                Math.Max(1, (int)Math.Ceiling(ex.RetryAfter.TotalSeconds))
                        }
                    });
            }
            catch (Exception ex)
            {
                Debug.WriteLine($"Unexpected conversion pipeline runtime error occurred: {ex}");
                return StatusCode(StatusCodes.Status500InternalServerError, "An unexpected anomaly interrupted core conversion processing steps.");
            }
        }

        /// <summary>
        /// Orchestrates concurrent conversions for an array of payloads, optimizing performance on specific CPU layouts.
        /// </summary>
        /// <param name="request">The request payload containing multiple target items.</param>
        /// <returns>An ordered collection listing processed transformations.</returns>
        [HttpPost("convert-batch")]
        [ProducesResponseType(typeof(IEnumerable<string>), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status500InternalServerError)]
        public async Task<IActionResult> ConvertBatchAsync([FromBody] BatchRequest request)
        {
            if (request == null || request.Texts == null)
            {
                return BadRequest("The batch conversion structural payload or input sequence context cannot be null values.");
            }

            if (request.Choice < 1 || request.Choice > 13)
            {
                return BadRequest(new
                {
                    code = "INVALID_CHOICE",
                    message = "Choice must be an integer between 1 and 13."
                });
            }

            var batchTexts = request.Texts.ToList();
            long batchBytes = 0;

            for (int index = 0; index < batchTexts.Count; index++)
            {
                string? batchText = batchTexts[index];
                if (string.IsNullOrWhiteSpace(batchText))
                {
                    return ValidationProblem(
                        new ValidationProblemDetails(
                            new Dictionary<string, string[]>
                            {
                                [$"{nameof(request.Texts)}[{index}]"] =
                                    new[] { "Batch text is required and cannot contain only whitespace." }
                            })
                        {
                            Status = StatusCodes.Status400BadRequest,
                            Title = "One or more batch fields are invalid."
                        });
                }

                batchBytes += Encoding.UTF8.GetByteCount(batchText);
            }

            if (batchBytes > 5 * 1024 * 1024)
            {
                return StatusCode(
                    StatusCodes.Status413PayloadTooLarge,
                    new
                    {
                        code = "PAYLOAD_TOO_LARGE",
                        message = "The cumulative batch payload exceeds the 5 MiB limit."
                    });
            }

            var validationResults = new List<ValidationResult>();
            if (!Validator.TryValidateObject(
                    request,
                    new ValidationContext(request),
                    validationResults,
                    validateAllProperties: true))
            {
                var errors = validationResults
                    .GroupBy(result => result.MemberNames.FirstOrDefault() ?? "request")
                    .ToDictionary(
                        group => group.Key,
                        group => group.Select(result => result.ErrorMessage ?? "Invalid value.")
                            .ToArray());

                long totalBytes = request.Texts
                    .Where(text => text != null)
                    .Sum(text => (long)Encoding.UTF8.GetByteCount(text!));

                if (totalBytes > 5 * 1024 * 1024)
                {
                    return StatusCode(
                        StatusCodes.Status413PayloadTooLarge,
                        new
                        {
                            code = "PAYLOAD_TOO_LARGE",
                            message = "The cumulative batch payload exceeds the 5 MiB limit."
                        });
                }

                return ValidationProblem(
                    new ValidationProblemDetails(errors)
                    {
                        Status = StatusCodes.Status400BadRequest,
                        Title = "One or more batch fields are invalid."
                    });
            }

            try
            {
                // Delegate downstream to the underlying parallelization management framework
                IEnumerable<string> results = await _service.ConvertBatchAsync(request.Texts, request.Choice);
                return Ok(results);
            }
            catch (ArgumentException ex)
            {
                // Catch payload security size violations emitted during initial structural calculation steps
                return BadRequest(ex.Message);
            }
            catch (NativeCircuitOpenException ex)
            {
                Response.Headers.RetryAfter =
                    Math.Max(1, (int)Math.Ceiling(ex.RetryAfter.TotalSeconds)).ToString();
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new ProblemDetails
                {
                    Status = StatusCodes.Status503ServiceUnavailable,
                    Title = "Native Service Unavailable",
                    Detail = ex.Message,
                    Instance = HttpContext.Request.Path
                });
            }
            catch (Exception ex)
            {
                Debug.WriteLine($"Unexpected parallel engine batch anomaly intercepted: {ex}");
                return StatusCode(StatusCodes.Status500InternalServerError, "Internal parallel pipeline task orchestration error.");
            }
        }
    }
}