// SPDX-License-Identifier: Apache-2.0

/**************************************************************************************************
 * File         : CircuitBreakerTests.cs
 *
 * Copyright    : (c) 2016-2026 Nitish Singh. All rights reserved.
 * License      : Licensed under the Apache License, Version 2.0.
 *
 * Description  : Circuit breaker unit tests for native interop resilience.
 * Author       : Nitish Singh <me.singhnitish@yandex.com>
 **************************************************************************************************/

using System;
using StringConversionAPI.Services;
using Xunit;

namespace CaseConversion.Tests.Integration;

public sealed class CircuitBreakerTests
{
    [Fact]
    [Trait("Category", "CircuitBreaker")]
    public void OpensAfterFailureThresholdAndReturns503Exception()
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
