using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.OpenApi;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using System.Diagnostics;
using System.Net.Http;
using System.Threading.RateLimiting;
using System.Runtime.InteropServices;
using System.Text.Json;
using TextOps.Api.Services.Interop;

var builder = WebApplication.CreateBuilder(args);

string dictionaryPath =
    builder.Configuration["Lexis:DictionaryPath"]
    ?? (OperatingSystem.IsMacOS()
        ? "/opt/homebrew/share/hunspell/en_US"
        : "/usr/share/hunspell/en_US");

// 1. ADD SERVICES TO THE CONTAINER

// Add required abstractions for API exploration and Controller endpoint routing
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddHealthChecks();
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

// Configure the OpenAPI/Swagger generation engine
builder.Services.AddSwaggerGen(options =>
{
    options.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "Text Operations Spellcheck API",
        Version = "v1",
        Description = "High-performance processing gateway leveraging native unmanaged C++ spellchecking engines."
    });
});

// Register the native interop orchestration manager as a structured singleton service target
builder.Services.AddSingleton<IManagedSpellCheckService>(sp =>
{
    string configuredLibraryPath =
        builder.Configuration["Lexis:NativeLibraryPath"] ?? string.Empty;

    try
    {
        return new ManagedSpellCheckService(
            dictionaryPath,
            string.IsNullOrWhiteSpace(configuredLibraryPath)
                ? null
                : configuredLibraryPath);
    }
    catch (DllNotFoundException ex)
    {
        return new UnavailableSpellCheckService(
            $"Lexis native library is unavailable: {ex.Message}");
    }
});

var app = builder.Build();

// 2. CONFIGURE THE HTTP REQUEST PIPELINE

// Always expose Swagger documentation files and the interactive UI playground
app.UseSwagger();
app.UseSwaggerUI(options =>
{
    options.SwaggerEndpoint("/swagger/v1/swagger.json", "TextOps Spellcheck API v1");
    options.RoutePrefix = string.Empty; // Mounts the Swagger dashboard documentation interface directly at the root URL
});

app.UseAuthorization();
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
                detail = "The native spelling operation timed out.";
                break;
            case HttpRequestException:
                statusCode = StatusCodes.Status502BadGateway;
                title = "Bad Gateway";
                detail = "An upstream spelling dependency returned an invalid response.";
                break;
            case Microsoft.AspNetCore.Http.BadHttpRequestException badRequest:
                statusCode = badRequest.StatusCode;
                title = statusCode == StatusCodes.Status413PayloadTooLarge
                    ? "Payload Too Large"
                    : "Bad Request";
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
        StatusCodes.Status503ServiceUnavailable => ("Service Unavailable", "The native spelling service is temporarily unavailable."),
        StatusCodes.Status504GatewayTimeout => ("Gateway Timeout", "The native spelling service did not respond in time."),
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
app.MapGet("/health/ready", (IManagedSpellCheckService spellCheckService) =>
{
    if (spellCheckService is UnavailableSpellCheckService)
    {
        return Results.StatusCode(503);
    }

    return Results.Ok("Ready");
});

// Route incoming requests directly to your SpellCheckController endpoints
if (app.Environment.IsEnvironment("Testing"))
{
    app.MapControllers();
}
else
{
    app.MapControllers().RequireRateLimiting("api");
}

app.Run();

public partial class Program { }