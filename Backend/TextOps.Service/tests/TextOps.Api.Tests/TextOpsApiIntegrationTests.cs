using System.Net;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using TextOps.Api.Services.Interop;
using Xunit;

namespace TextOps.Api.Tests;

public sealed class TextOpsApiIntegrationTests
    : IClassFixture<TextOpsApiTestFactory>
{
    private readonly HttpClient _client;

    public TextOpsApiIntegrationTests(TextOpsApiTestFactory factory)
    {
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task CheckEndpointRejectsWhitespace()
    {
        using var response = await _client.GetAsync("/api/v1/SpellCheck/check?word=%20%20");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task CheckEndpointRejectsOversizedWord()
    {
        string word = new('a', 1025);
        using var response = await _client.GetAsync(
            $"/api/v1/SpellCheck/check?word={word}");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task CheckEndpointReturnsSpellCheckResult()
    {
        using var response = await _client.GetAsync(
            "/api/v1/SpellCheck/check?word=apple");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Contains("isCorrect", await response.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task LiveHealthEndpointReturnsOk()
    {
        using var response = await _client.GetAsync("/health/live");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task UnknownRouteReturnsProblemDetailsNotFound()
    {
        using var response = await _client.GetAsync("/api/v1/does-not-exist");

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Contains("application/problem+json", response.Content.Headers.ContentType?.ToString());
    }

    [Fact]
    public async Task UnsupportedMediaTypeReturnsProblemDetails()
    {
        using var response = await _client.PostAsync(
            "/api/v1/SpellCheck/dictionary/extend",
            new StringContent("\"apple\""));

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
    }
}

public sealed class TextOpsApiTestFactory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.ConfigureTestServices(services =>
        {
            services.RemoveAll<IManagedSpellCheckService>();
            services.AddSingleton<IManagedSpellCheckService, FakeSpellCheckService>();
        });
    }
}

public sealed class FakeSpellCheckService : IManagedSpellCheckService
{
    public SpellCheckResult VerifyWord(string word) =>
        new(word.Equals("apple", StringComparison.OrdinalIgnoreCase), Array.Empty<string>());

    public void AddWordToPersonalDictionary(string word)
    {
    }

    public void Dispose()
    {
    }
}
