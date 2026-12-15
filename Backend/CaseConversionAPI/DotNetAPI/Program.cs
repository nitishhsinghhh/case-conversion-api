/**************************************************************************************************
 * File         : Program.cs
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
 * Description  : Application bootstrap and initialization entry point for the Word Case REST API.
 *                Assembles dependency injection graphs, telemetry pipelines, security engines,
 *                and the HTTP middleware processing pipeline.
 *
 * Author       : Nitish Singh <me.singhnitish@yandex.com>
 *
 * Revision History:
 * ------------------------------------------------------------------------------------------------
 * Version     Date           Author           Description
 * ------------------------------------------------------------------------------------------------
 * 1.0         2026-04-11     Nitish Singh     Initial implementation of application bootstrap.
 * 1.1         2026-04-16     Nitish Singh     Optimized DI lifetime scopes and refined CORS handling.
 * 1.2         2026-04-18     Nitish Singh     Integrated OpenTelemetry (OTLP) for distributed tracing
 *                                             across unmanaged ABI boundaries; corrected namespaces.
 * 1.3         2026-05-06     Nitish Singh     Restructured middleware sequence for CORS preflight
 *                                             compliance and pinned server endpoints.
 * 1.4         2026-06-01     Nitish Singh     Containerized ecosystem updates: Decoupled hardcoded local
 *                                             bindings and parameterized OpenTelemetry target endpoints.
 * 1.5         2026-06-15     Nitish Singh     Standardized XML engineering metrics and enforced 
 *                                             production-grade JWT authentication/authorization schemas.
 **************************************************************************************************/

using System;
using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Threading.RateLimiting;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.AspNetCore.Mvc.Authorization;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;
using OpenTelemetry;
using OpenTelemetry.Exporter;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;
using StringConversionAPI.Services;

WebApplicationBuilder builder = WebApplication.CreateBuilder(args);

// ================================================================================================
// 1. SERVICES CONFIGURATION (Dependency Injection Engine)
// ================================================================================================

string otelEndpoint = builder.Configuration["OTEL_EXPORTER_OTLP_ENDPOINT"] ?? "http://localhost:4317";
const string ServiceName = "CaseConversion-Gateway";

builder.Services.AddOpenTelemetry()
    .ConfigureResource(resource => resource.AddService(ServiceName))
    .WithTracing(tracing => tracing
        .AddSource("CaseConversion.Engine")
        .AddAspNetCoreInstrumentation()
        .AddHttpClientInstrumentation()
        .AddOtlpExporter(options =>
        {
            options.Endpoint = new Uri(otelEndpoint);
            options.ExportProcessorType = ExportProcessorType.Batch;
        }));

IConfigurationSection jwtSettings = builder.Configuration.GetSection("Jwt");
byte[] key = Encoding.UTF8.GetBytes("SuperSecretKey_NitishSingh_2026_HighPerformance");

builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
    options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
})
.AddJwtBearer(options =>
{
    options.Events = new JwtBearerEvents
    {
        OnTokenValidated = context =>
        {
            // Log successful authentications via underlying tracing blocks if necessary
            return Task.CompletedTask;
        },
        OnAuthenticationFailed = context =>
        {
            return Task.CompletedTask;
        }
    };

    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = jwtSettings["Issuer"] ?? "CaseConversion-Gateway",
        ValidAudience = jwtSettings["Audience"] ?? "CaseConversion-Client",
        IssuerSigningKey = new SymmetricSecurityKey(key),
        ClockSkew = TimeSpan.Zero
    };
});

builder.Services.AddControllers(options =>
{
    // Bypass authorization blocks only during localized structural integration testing runs
    if (builder.Environment.IsEnvironment("Testing"))
    {
        options.Filters.Add(new AllowAnonymousFilter());
    }
})
.AddJsonOptions(options =>
{
    options.JsonSerializerOptions.PropertyNameCaseInsensitive = true;
    options.JsonSerializerOptions.PropertyNamingPolicy = System.Text.Json.JsonNamingPolicy.CamelCase;
});

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddProblemDetails();
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddFixedWindowLimiter("api", limiter =>
    {
        limiter.PermitLimit = 1000;
        limiter.Window = TimeSpan.FromMinutes(1);
        limiter.QueueLimit = 0;
    });
});
builder.Services.AddHealthChecks();

builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v3", new OpenApiInfo
    {
        Title = "Word Case Polyglot API",
        Version = "v3",
        Description = "High-performance processing gateway leveraging C++ interop layers and distributed telemetry."
    });

    // Register JWT Bearer authentication.
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Description = "JWT Authorization header using the Bearer scheme.",
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT"
    });

    // Apply the Bearer authentication requirement globally.
    c.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference("Bearer", document)] = []
    });
});

builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyHeader()
              .AllowAnyMethod()
              .SetPreflightMaxAge(TimeSpan.FromMinutes(30));
    });
});

// Register Core Components within Stateless Lifetime Boundaries
builder.Services.AddSingleton<ITokenService, TokenService>();
builder.Services.AddSingleton<ProcessStringService>();

WebApplication app = builder.Build();

// ================================================================================================
// 2. MIDDLEWARE PIPELINE (Deterministic Processing Order)
// ================================================================================================

// Enforce standard OpenAPI definition exposing strategies
app.UseSwagger(options =>
{
    options.OpenApiVersion = OpenApiSpecVersion.OpenApi3_1;
});
app.UseSwaggerUI(c =>
{
    c.SwaggerEndpoint("/swagger/v3/swagger.json", "Word Case API v3 Documentation");
    c.RoutePrefix = string.Empty;
});

// Routing must precede CORS and Security filters
app.UseRouting();
app.UseCors();
app.UseRateLimiter();

app.UseExceptionHandler(errorApp =>
{
    errorApp.Run(async context =>
    {
        int statusCode;
        string title;
        string detail;

        var exceptionFeature = context.Features.Get<Microsoft.AspNetCore.Diagnostics.IExceptionHandlerFeature>();
        Exception? exception = exceptionFeature?.Error;

        switch (exception)
        {
            case TimeoutException:
                statusCode = StatusCodes.Status504GatewayTimeout;
                title = "Gateway Timeout";
                detail = "The request timed out while waiting for an upstream operation.";
                break;
            case HttpRequestException:
                statusCode = StatusCodes.Status502BadGateway;
                title = "Bad Gateway";
                detail = "An upstream HTTP dependency returned an invalid or unavailable response.";
                break;
            case Microsoft.AspNetCore.Http.BadHttpRequestException badRequest:
                statusCode = badRequest.StatusCode;
                title = statusCode switch
                {
                    400 => "Bad Request",
                    413 => "Payload Too Large",
                    415 => "Unsupported Media Type",
                    _ => "Request Error"
                };
                detail = badRequest.Message;
                break;
            default:
                statusCode = StatusCodes.Status500InternalServerError;
                title = "Internal Server Error";
                detail = "An unexpected server error occurred.";
                break;
        }

        context.Response.StatusCode = statusCode;
        context.Response.ContentType = "application/problem+json";
        var problem = new ProblemDetails
        {
            Status = statusCode,
            Title = title,
            Detail = detail,
            Instance = context.Request.Path,
            Extensions =
            {
                ["traceId"] = Activity.Current?.Id ?? context.TraceIdentifier
            }
        };
        await context.Response.WriteAsync(JsonSerializer.Serialize(problem));
    });
});

app.UseStatusCodePages(async statusContext =>
{
    var context = statusContext.HttpContext;
    int statusCode = context.Response.StatusCode;

    if (context.Response.HasStarted)
    {
        return;
    }

    (string title, string detail) = statusCode switch
    {
        StatusCodes.Status400BadRequest => ("Bad Request", "The request is invalid."),
        StatusCodes.Status401Unauthorized => ("Unauthorized", "Authentication is required."),
        StatusCodes.Status403Forbidden => ("Forbidden", "You do not have permission to access this resource."),
        StatusCodes.Status404NotFound => ("Not Found", "The requested resource was not found."),
        StatusCodes.Status405MethodNotAllowed => ("Method Not Allowed", "The HTTP method is not allowed for this resource."),
        StatusCodes.Status413PayloadTooLarge => ("Payload Too Large", "The request payload exceeds the configured limit."),
        StatusCodes.Status415UnsupportedMediaType => ("Unsupported Media Type", "The request content type is not supported."),
        StatusCodes.Status429TooManyRequests => ("Too Many Requests", "The request rate limit was exceeded."),
        StatusCodes.Status502BadGateway => ("Bad Gateway", "An upstream service returned an invalid response."),
        StatusCodes.Status503ServiceUnavailable => ("Service Unavailable", "The service is temporarily unavailable."),
        StatusCodes.Status504GatewayTimeout => ("Gateway Timeout", "The upstream service did not respond in time."),
        _ => ("HTTP Error", "The request could not be completed.")
    };

    context.Response.ContentType = "application/problem+json";
    var problem = new ProblemDetails
    {
        Status = statusCode,
        Title = title,
        Detail = detail,
        Instance = context.Request.Path,
        Extensions =
        {
            ["traceId"] = Activity.Current?.Id ?? context.TraceIdentifier
        }
    };
    await context.Response.WriteAsync(JsonSerializer.Serialize(problem));
});
app.MapHealthChecks("/health/live");
app.MapHealthChecks("/health/ready");

if (!app.Environment.IsEnvironment("Testing"))
{
    app.UseAuthentication();
    app.UseAuthorization();
}

if (app.Environment.IsEnvironment("Testing"))
{
    app.MapControllers();
}
else
{
    app.MapControllers().RequireRateLimiting("api");
}

app.Run();

/// <summary>
/// Exposes assembly hooks targeting runtime components inside integration testing fixtures.
/// </summary>
public partial class Program { }