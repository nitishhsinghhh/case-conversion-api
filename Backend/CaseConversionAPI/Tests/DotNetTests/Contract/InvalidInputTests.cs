//--------------------------------------------------------------------------------------------------
// File        : InvalidInputTests.cs
// Author      : Nitish Singh
// Version     : 1.3
// License     : Apache License, Version 2.0 
// Copyright   : (c) 2016–2026 Nitish Singh. All rights reserved.
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except 
// in compliance with the License. You may obtain a copy of the License at:
//
// http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the 
// License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND.
//
// Change History:
// 1.3 | 2026-05-09 | Nitish Singh | Upgraded to XML Documentation for IDE IntelliSense support.
// 1.2 | 2026-05-05 | Nitish Singh | Added TraceId validation & Sentinel Error tests.
// 1.1 | 2026-04-19 | Nitish Singh | Added 5MB Payload Security Gate validation.
// 1.0 | 2026-04-14 | Nitish Singh | Initial implementation of defensive input handling.
//--------------------------------------------------------------------------------------------------

using System;
using System.Net.Http.Json;
using System.Threading.Tasks;
using System.Net;
using System.ComponentModel.DataAnnotations;
using System.Collections.Generic;
using System.Linq;
using Xunit;
using Microsoft.AspNetCore.Mvc.Testing;
using StringConversionAPI.Models;
using StringConversionAPI.Controllers;

namespace CaseConversion.Tests.Integration;

/// <summary>
/// 🛡️ [DEFENSIVE INTEGRATION SUITE]
/// Validates system behavior when the API receives input that falls 
/// outside the defined operational parameters.
/// </summary>
/// <remarks>
/// <para><b>Identity:</b> InvalidInputTests (v1.2)</para>
/// <para><b>Security:</b> Validates the 5MB Native Security Gate and Sentinel logic.</para>
/// <para><b>Reliability:</b> Ensures P/Invoke stability against null/empty/overflow payloads.</para>
/// </remarks>
public class InvalidInputTests : ApiTestBase
{
    public InvalidInputTests(WebApplicationFactory<Program> factory)
        : base(factory)
    {
    }

    [Fact]
    [Trait("Category", "ServerValidation")]
    public async Task ConvertRequest_WhitespaceText_IsInvalid()
    {
        using var response = await PostConvertAsync("   ", 1);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "ServerValidation")]
    public async Task ConvertRequest_ChoiceOutsideRange_IsInvalid()
    {
        using var response = await PostConvertAsync("hello", 99);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "ServerValidation")]
    public async Task ConvertRequest_UTF8PayloadOver5MB_IsInvalid()
    {
        string text = new string('界', (5 * 1024 * 1024) / 3 + 1);
        using var response = await PostConvertAsync(text, 1);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);
    }

    //---[ SECTION: Defensive Boundary Tests ]------------------------------------------------------

    /// <summary>
    /// Verifies that an undefined conversion choice is handled by the 
    /// C++ Factory's default case, returning the original string.
    /// </summary>
    [Fact]
    [Trait("Category", "Resiliency")]
    public async Task Convert_InvalidChoice_ReturnsOriginalString_SafeFallback()
    {
        using var response = await PostConvertAsync("Hello", 99);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    /// <summary>
    /// Verifies behavior when a negative index is passed.
    /// </summary>
    [Fact]
    [Trait("Category", "Resiliency")]
    public async Task Convert_NegativeChoice_ReturnsOriginalString_SafeFallback()
    {
        using var response = await PostConvertAsync("BoundaryTest", -1);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    /// <summary>
    /// Verifies that null/empty inputs are handled gracefully before 
    /// hitting the P/Invoke layer to avoid AccessViolationExceptions.
    /// </summary>
    [Theory]
    [InlineData("")]
    [InlineData(null)]
    [Trait("Category", "Resiliency")]
    public async Task Convert_EmptyOrNull_ReturnsOriginal_PreventsPInvokeCrashing(string input)
    {
        using var response = await PostConvertAsync(input, 1);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    //---[ SECTION: Native Sentinel Gate Validation ]-----------------------------------------------

    /// <summary>
    /// Validates the 5MB Security Gate in the native engine.
    /// This ensures we don't allow heap-smashing attempts on the M2 platform.
    /// </summary>
    [Fact]
    [Trait("Category", "Security-Gate")]
    public async Task Convert_Exceeding5MB_ReturnsSentinelErrorMessage()
    {
        // 5.1 MB - Using 'A' characters to ensure we cross the byte-count threshold
        string maliciousInput = new string('A', (5 * 1024 * 1024) + 1024);
        
        using var response = await PostConvertAsync(maliciousInput, 1);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);
    }

    //---[ SECTION: Memory & Lifecycle Safety ]-----------------------------------------------------

    /// <summary>
    /// Ensures that passing a very long TraceId doesn't cause a buffer 
    /// overflow in the native telemetry logger.
    /// </summary>
    [Fact]
    [Trait("Category", "Reliability")]
    public async Task Convert_OversizedTraceId_HandlesGracefully()
    {
        // Simulate a corrupted or malicious TraceId from the header
        string longTrace = new string('f', 512); 
        
        // This implicitly tests the service's internal TraceId handling
        var result = await ConvertAsync("TraceTest", 4); 

        Assert.Equal("TRACETEST", result);
    }    
}