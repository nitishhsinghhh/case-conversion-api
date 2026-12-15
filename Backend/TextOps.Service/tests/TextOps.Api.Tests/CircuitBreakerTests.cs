using TextOps.Api.Services.Interop;
using Xunit;

namespace TextOps.Api.Tests;

public sealed class CircuitBreakerTests
{
    [Fact]
    [Trait("Category", "CircuitBreaker")]
    public void OpensAfterFailureThreshold()
    {
        var breaker = new NativeCircuitBreaker(failureThreshold: 2, breakDurationSeconds: 30);

        Assert.Throws<InvalidOperationException>(() =>
            breaker.Execute(() => throw new InvalidOperationException("native failure")));
        Assert.Throws<InvalidOperationException>(() =>
            breaker.Execute(() => throw new InvalidOperationException("native failure")));
        Assert.Throws<NativeCircuitOpenException>(() =>
            breaker.Execute(() => "unexpected"));
    }

    [Fact]
    [Trait("Category", "CircuitBreaker")]
    public void SuccessClosesCircuit()
    {
        var breaker = new NativeCircuitBreaker(failureThreshold: 2, breakDurationSeconds: 30);

        Assert.Throws<InvalidOperationException>(() =>
            breaker.Execute(() => throw new InvalidOperationException("native failure")));

        Assert.Equal("ok", breaker.Execute(() => "ok"));
    }
}
