// SPDX-License-Identifier: Apache-2.0

/**************************************************************************************************
 * File         : NativeCircuitBreaker.cs
 *
 * Copyright    : (c) 2016-2026 Nitish Singh. All rights reserved.
 * License      : Licensed under the Apache License, Version 2.0.
 *
 * Description  : Circuit breaker protecting native conversion interop calls.
 * Author       : Nitish Singh <me.singhnitish@yandex.com>
 **************************************************************************************************/

namespace StringConversionAPI.Services;

public sealed class NativeCircuitOpenException : Exception
{
    public NativeCircuitOpenException(TimeSpan retryAfter)
        : base("The native execution circuit is open. The native boundary is temporarily unavailable.")
    {
        RetryAfter = retryAfter;
    }

    public TimeSpan RetryAfter { get; }
}

public sealed class NativeCircuitBreaker
{
    private readonly object _gate = new();
    private readonly int _failureThreshold;
    private readonly TimeSpan _breakDuration;
    private CircuitState _state = CircuitState.Closed;
    private int _consecutiveFailures;
    private DateTimeOffset _opensUntil;
    private bool _trialCallInProgress;

    public NativeCircuitBreaker(int failureThreshold = 5, int breakDurationSeconds = 30)
    {
        _failureThreshold = failureThreshold;
        _breakDuration = TimeSpan.FromSeconds(breakDurationSeconds);
    }

    public T Execute<T>(Func<T> operation)
    {
        lock (_gate)
        {
            if (_state == CircuitState.Open)
            {
                if (DateTimeOffset.UtcNow < _opensUntil)
                {
                    throw new NativeCircuitOpenException(_opensUntil - DateTimeOffset.UtcNow);
                }

                _state = CircuitState.HalfOpen;
            }

            if (_state == CircuitState.HalfOpen)
            {
                if (_trialCallInProgress)
                {
                    throw new NativeCircuitOpenException(TimeSpan.FromSeconds(1));
                }

                _trialCallInProgress = true;
            }
        }

        try
        {
            T result = operation();
            RecordSuccess();
            return result;
        }
        catch (Exception exception) when (exception is not NativeCircuitOpenException)
        {
            RecordFailure();
            throw;
        }
    }

    public void Execute(Action operation)
    {
        Execute(() =>
        {
            operation();
            return true;
        });
    }

    private void RecordSuccess()
    {
        lock (_gate)
        {
            _consecutiveFailures = 0;
            _trialCallInProgress = false;
            _state = CircuitState.Closed;
        }
    }

    private void RecordFailure()
    {
        lock (_gate)
        {
            _trialCallInProgress = false;
            _consecutiveFailures++;

            if (_state == CircuitState.HalfOpen ||
                _consecutiveFailures >= _failureThreshold)
            {
                _state = CircuitState.Open;
                _opensUntil = DateTimeOffset.UtcNow.Add(_breakDuration);
            }
        }
    }

    private enum CircuitState
    {
        Closed,
        Open,
        HalfOpen
    }
}
