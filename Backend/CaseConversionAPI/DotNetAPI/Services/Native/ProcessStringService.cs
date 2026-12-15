
/**************************************************************************************************
 * File         : ProcessStringService.cs
 *
 * Copyright    : (c) 2016–2026 Nitish Singh. All rights reserved.
 * License      : Apache License, Version 2.0
 *
 * Description  : Thread-safe managed-to-native C++ interop service.
 *                Provides cross-platform native library loading, retry with exponential backoff,
 *                circuit breaker integration, parallel batch processing, OpenTelemetry
 *                instrumentation, and deterministic native resource cleanup.
 *
 * Author       : Nitish Singh
 *
 * Revision History:
 * ------------------------------------------------------------------------------------------------
 * Version     Date           Description
 * ------------------------------------------------------------------------------------------------
 * 1.0         2026-04-11     Initial native interop implementation.
 * 1.1         2026-04-13     Added explicit unmanaged memory ownership.
 * 1.2         2026-04-18     Added OpenTelemetry instrumentation.
 * 1.3         2026-04-19     Added parallel batch processing.
 * 1.4         2026-04-19     Added native memory safety limits.
 * 1.5         2026-05-05     Corrected UTF-8 byte-count handling.
 * 1.6         2026-05-30     Added retry and circuit breaker integration.
 * 1.7         2026-12-15     Hardened native library lifetime, constructor rollback,
 *                            concurrent disposal, and parallel execution.
 **************************************************************************************************/

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace StringConversionAPI.Services
{
    /// <summary>
    /// Provides thread-safe orchestration between the managed .NET runtime
    /// and the unmanaged native C++ string processing engine.
    ///
    /// Supports concurrent native execution while ensuring that the native
    /// library remains loaded until all active calls have completed.
    /// </summary>
    public sealed class ProcessStringService : IDisposable
    {
        #region Performance and Security Constants

        /// <summary>
        /// Maximum concurrent native batch operations.
        /// </summary>
        private const int MaxNativeParallelism = 4;

        /// <summary>
        /// Maximum aggregate batch payload size in bytes.
        /// </summary>
        private const long MaxBatchPayloadBytes = 5L * 1024 * 1024;

        /// <summary>
        /// Maximum number of native library loading attempts.
        /// </summary>
        private const int MaxLoadRetries = 3;

        /// <summary>
        /// Initial retry delay in milliseconds.
        /// </summary>
        private const int InitialRetryDelayMilliseconds = 50;

        #endregion

        #region Native Delegates

        [UnmanagedFunctionPointer(
            CallingConvention.Cdecl,
            CharSet = CharSet.Ansi)]
        private delegate IntPtr ProcessStringDelegate(
            [MarshalAs(UnmanagedType.LPUTF8Str)] string input,
            int len,
            int choice,
            [MarshalAs(UnmanagedType.LPUTF8Str)] string traceId);

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate void FreeStringDelegate(IntPtr pointer);

        #endregion

        #region Private Fields

        private readonly ProcessStringDelegate _processString;

        private readonly FreeStringDelegate _freeStringDelegate;

        private readonly IntPtr _libraryHandle;

        private readonly NativeCircuitBreaker _nativeCircuitBreaker = new();

        /// <summary>
        /// Allows concurrent conversions while preventing native library
        /// unloading until all active conversions have completed.
        /// </summary>
        private readonly ReaderWriterLockSlim _lifecycleLock =
            new(LockRecursionPolicy.NoRecursion);

        private bool _disposed;

        private static readonly ActivitySource _activitySource =
            new("CaseConversion.Engine");

        #endregion

        #region Constructor and Finalizer

        /// <summary>
        /// Initializes the native processing service.
        /// Loads the platform-specific native library and resolves its exports.
        /// </summary>
        /// <exception cref="PlatformNotSupportedException">
        /// The operating system is not supported.
        /// </exception>
        /// <exception cref="DllNotFoundException">
        /// The native library cannot be loaded.
        /// </exception>
        public ProcessStringService()
        {
            string[] candidates = GetLibraryCandidates();

            Exception? loadException = null;
            IntPtr loadedHandle = IntPtr.Zero;

            foreach (string candidate in candidates)
            {
                string fullPath = Path.Join(
                    AppContext.BaseDirectory,
                    candidate);

                try
                {
                    loadedHandle = LoadLibraryWithRetry(fullPath);

                    if (loadedHandle != IntPtr.Zero)
                    {
                        break;
                    }
                }
                catch (DllNotFoundException exception)
                {
                    loadException = exception;
                }
            }

            if (loadedHandle == IntPtr.Zero)
            {
                throw new DllNotFoundException(
                    $"Unable to load ProcessStringDLL from " +
                    $"{AppContext.BaseDirectory}.",
                    loadException);
            }

            try
            {
                IntPtr processAddress = NativeLibrary.GetExport(
                    loadedHandle,
                    "processStringDLL");

                IntPtr freeAddress = NativeLibrary.GetExport(
                    loadedHandle,
                    "freeString");

                ProcessStringDelegate processDelegate =
                    Marshal.GetDelegateForFunctionPointer<ProcessStringDelegate>(
                        processAddress);

                FreeStringDelegate freeDelegate =
                    Marshal.GetDelegateForFunctionPointer<FreeStringDelegate>(
                        freeAddress);

                // Publish the native resources only after initialization succeeds.
                _processString = processDelegate;
                _freeStringDelegate = freeDelegate;
                _libraryHandle = loadedHandle;
            }
            catch
            {
                // Roll back native library acquisition if initialization fails.
                NativeLibrary.Free(loadedHandle);
                throw;
            }
        }

        /// <summary>
        /// Finalization fallback for native library cleanup.
        /// </summary>
        ~ProcessStringService()
        {
            Dispose(false);
        }

        #endregion

        #region Platform Library Resolution

        /// <summary>
        /// Returns platform-specific native library names.
        /// </summary>
        private static string[] GetLibraryCandidates()
        {
            if (RuntimeInformation.IsOSPlatform(OSPlatform.Windows))
            {
                return new[]
                {
                    "ProcessStringDLL.dll",
                    "libProcessStringDLL.dll"
                };
            }

            if (RuntimeInformation.IsOSPlatform(OSPlatform.Linux))
            {
                return new[]
                {
                    "libProcessStringDLL.so",
                    "ProcessStringDLL.so"
                };
            }

            if (RuntimeInformation.IsOSPlatform(OSPlatform.OSX))
            {
                return new[]
                {
                    "libProcessStringDLL.dylib",
                    "ProcessStringDLL.dylib"
                };
            }

            throw new PlatformNotSupportedException(
                "The executing operating system is not supported.");
        }

        #endregion

        #region Public Conversion Methods

        /// <summary>
        /// Converts a single input string using the native processing engine.
        /// </summary>
        /// <param name="input">Input text.</param>
        /// <param name="choice">Conversion algorithm identifier.</param>
        /// <returns>Converted text.</returns>
        public string Convert(string input, int choice)
        {
            ArgumentNullException.ThrowIfNull(input);

            return _nativeCircuitBreaker.Execute(
                () => ConvertCore(input, choice));
        }

        /// <summary>
        /// Performs native string conversion while protecting the native
        /// library lifetime against concurrent disposal.
        /// </summary>
        private string ConvertCore(string input, int choice)
        {
            _lifecycleLock.EnterReadLock();

            try
            {
                ObjectDisposedException.ThrowIf(_disposed, this);

                if (string.IsNullOrEmpty(input))
                {
                    return input;
                }

                using Activity? activity = _activitySource.StartActivity(
                    "Native-C++-Process",
                    ActivityKind.Internal);

                int byteCount = Encoding.UTF8.GetByteCount(input);

                string traceId =
                    Activity.Current?.TraceId.ToString()
                    ?? "no-trace-context";

                activity?.SetTag("app.operation", "Convert");
                activity?.SetTag("conversion.choice", choice);
                activity?.SetTag("input.length", input.Length);
                activity?.SetTag("input.byte_count", byteCount);
                activity?.SetTag("trace_id", traceId);

                using Activity? nativeActivity = _activitySource.StartActivity(
                    "native.processString",
                    ActivityKind.Internal);

                nativeActivity?.SetTag(
                    "native.method",
                    "processStringDLL");

                nativeActivity?.SetTag("input.byte_count", byteCount);
                nativeActivity?.SetTag("choice", choice);

                IntPtr resultPointer = IntPtr.Zero;

                try
                {
                    Stopwatch stopwatch = Stopwatch.StartNew();

                    resultPointer = _processString(
                        input,
                        byteCount,
                        choice,
                        traceId);

                    stopwatch.Stop();

                    nativeActivity?.SetTag(
                        "native.execution_time_ms",
                        stopwatch.Elapsed.TotalMilliseconds);

                    if (resultPointer == IntPtr.Zero)
                    {
                        activity?.SetStatus(ActivityStatusCode.Ok);
                        return string.Empty;
                    }

                    string result =
                        Marshal.PtrToStringUTF8(resultPointer)
                        ?? string.Empty;

                    activity?.SetTag("output.length", result.Length);

                    activity?.SetTag(
                        "output.byte_count",
                        Encoding.UTF8.GetByteCount(result));

                    if (result == "ERROR_BUFFER_OVERFLOW_LIMIT_5MB")
                    {
                        activity?.SetStatus(
                            ActivityStatusCode.Error,
                            "Native input exceeded the 5 MiB allocation limit.");

                        activity?.SetTag(
                            "error.code",
                            "BUFFER_OVERFLOW_LIMIT");
                    }
                    else
                    {
                        activity?.SetStatus(ActivityStatusCode.Ok);
                    }

                    return result;
                }
                catch (Exception exception)
                {
                    activity?.SetStatus(
                        ActivityStatusCode.Error,
                        exception.Message);

                    activity?.SetTag(
                        "error.type",
                        exception.GetType().Name);

                    activity?.SetTag(
                        "error.message",
                        exception.Message);

                    throw;
                }
                finally
                {
                    // The read lock remains held until native memory is freed.
                    if (resultPointer != IntPtr.Zero)
                    {
                        _freeStringDelegate(resultPointer);
                    }
                }
            }
            finally
            {
                _lifecycleLock.ExitReadLock();
            }
        }

        /// <summary>
        /// Performs parallel batch processing while preserving input order.
        /// </summary>
        /// <param name="inputs">Input strings.</param>
        /// <param name="choice">Conversion algorithm identifier.</param>
        /// <returns>Ordered conversion results.</returns>
        public async Task<IEnumerable<string>> ConvertBatchAsync(
            IEnumerable<string> inputs,
            int choice)
        {
            ArgumentNullException.ThrowIfNull(inputs);

            List<string> inputList = inputs.ToList();

            if (inputList.Any(static input => input is null))
            {
                throw new ArgumentException(
                    "Batch inputs cannot contain null elements.",
                    nameof(inputs));
            }

            int count = inputList.Count;

            if (count == 0)
            {
                return Array.Empty<string>();
            }

            long totalByteCount = 0;

            foreach (string input in inputList)
            {
                totalByteCount += Encoding.UTF8.GetByteCount(input);

                if (totalByteCount > MaxBatchPayloadBytes)
                {
                    throw new ArgumentException(
                        $"Batch payload size ({totalByteCount} bytes) " +
                        $"exceeds the maximum permitted size " +
                        $"of {MaxBatchPayloadBytes} bytes.",
                        nameof(inputs));
                }
            }

            string[] results = new string[count];

            ParallelOptions options = new()
            {
                MaxDegreeOfParallelism = MaxNativeParallelism
            };

            await Parallel.ForEachAsync(
                Enumerable.Range(0, count),
                options,
                (index, cancellationToken) =>
                {
                    cancellationToken.ThrowIfCancellationRequested();

                    results[index] = Convert(
                        inputList[index],
                        choice);

                    return ValueTask.CompletedTask;
                });

            return results;
        }

        #endregion

        #region Disposal

        /// <summary>
        /// Releases native resources deterministically.
        /// </summary>
        public void Dispose()
        {
            Dispose(true);
            GC.SuppressFinalize(this);
        }

        /// <summary>
        /// Releases the native library after all active conversions finish.
        /// </summary>
        /// <param name="disposing">
        /// True when called explicitly; false when called by the finalizer.
        /// </param>
        private void Dispose(bool disposing)
        {
            _lifecycleLock.EnterWriteLock();

            try
            {
                if (_disposed)
                {
                    return;
                }

                if (_libraryHandle != IntPtr.Zero)
                {
                    NativeLibrary.Free(_libraryHandle);
                }

                _disposed = true;
            }
            finally
            {
                _lifecycleLock.ExitWriteLock();
            }
        }

        #endregion

        #region Native Library Loading

        /// <summary>
        /// Loads the native library with exponential backoff.
        /// </summary>
        /// <param name="path">Absolute native library path.</param>
        /// <returns>Loaded native library handle.</returns>
        private static IntPtr LoadLibraryWithRetry(string path)
        {
            int delay = InitialRetryDelayMilliseconds;

            using Activity? activity = _activitySource.StartActivity(
                "NativeLibrary.Load",
                ActivityKind.Internal);

            activity?.SetTag("native.library.path", path);
            activity?.SetTag("native.load.max_retries", MaxLoadRetries);

            Exception? lastException = null;

            for (int attempt = 1; attempt <= MaxLoadRetries; attempt++)
            {
                try
                {
                    activity?.SetTag("native.load.attempt", attempt);

                    IntPtr handle = NativeLibrary.Load(path);

                    if (handle != IntPtr.Zero)
                    {
                        activity?.SetStatus(ActivityStatusCode.Ok);
                        activity?.SetTag("native.load.success", true);

                        return handle;
                    }
                }
                catch (Exception exception) when (
                    exception is DllNotFoundException ||
                    exception is BadImageFormatException)
                {
                    lastException = exception;

                    activity?.AddEvent(
                        new ActivityEvent(
                            $"Native load attempt {attempt} failed: " +
                            exception.Message));
                }

                // Do not sleep after the final attempt.
                if (attempt < MaxLoadRetries)
                {
                    Thread.Sleep(delay);
                    delay *= 2;
                }
            }

            activity?.SetStatus(
                ActivityStatusCode.Error,
                "Native library loading failed.");

            activity?.SetTag("native.load.success", false);

            throw new DllNotFoundException(
                $"Failed to load native library after " +
                $"{MaxLoadRetries} attempts: {path}",
                lastException);
        }

        #endregion
    }
}
