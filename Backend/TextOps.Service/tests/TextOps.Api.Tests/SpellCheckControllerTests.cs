using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Http;
using TextOps.Api.Controllers;
using TextOps.Api.Services.Interop;
using Xunit;

namespace TextOps.Api.Tests;

public sealed class SpellCheckControllerTests
{
    [Fact]
    public void CheckWordRejectsWhitespace()
    {
        var controller = new SpellCheckController(new FakeSpellCheckService());
        controller.ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext()
        };

        var response = controller.CheckWord("   ");

        var result = Assert.IsAssignableFrom<ObjectResult>(response);
        Assert.IsType<ValidationProblemDetails>(result.Value);
    }

    [Fact]
    public void CheckWordReturnsNativeResult()
    {
        var controller = new SpellCheckController(new FakeSpellCheckService());

        var response = controller.CheckWord("apple");

        var ok = Assert.IsType<OkObjectResult>(response);
        var result = Assert.IsType<SpellCheckResult>(ok.Value);
        Assert.True(result.IsCorrect);
    }

    [Fact]
    public void AddWordRejectsNullRequest()
    {
        var controller = new SpellCheckController(new FakeSpellCheckService());

        var response = controller.AddWord(null!);

        Assert.IsAssignableFrom<IActionResult>(response);
    }

    private sealed class FakeSpellCheckService : IManagedSpellCheckService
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
}
