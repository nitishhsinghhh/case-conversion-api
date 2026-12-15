// SPDX-License-Identifier: Apache-2.0

/**************************************************************************************************
 * File         : HttpErrorTests.cs
 *
 * Copyright    : (c) 2016-2026 Nitish Singh. All rights reserved.
 * License      : Licensed under the Apache License, Version 2.0.
 *
 * Description  : Integration tests for ProblemDetails HTTP error responses.
 * Author       : Nitish Singh <me.singhnitish@yandex.com>
 **************************************************************************************************/

using System.Net;
using System.Net.Http;
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

namespace CaseConversion.Tests.Integration;

public sealed class HttpErrorTests : ApiTestBase
{
    public HttpErrorTests(WebApplicationFactory<Program> factory)
        : base(factory)
    {
    }

    [Fact]
    [Trait("Category", "HTTP-Errors")]
    public async Task UnknownRouteReturnsProblemDetailsNotFound()
    {
        using var response = await Client.GetAsync("/api/does-not-exist");

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Contains("application/problem+json",
            response.Content.Headers.ContentType?.ToString());
    }

    [Fact]
    [Trait("Category", "HTTP-Errors")]
    public async Task UnsupportedMediaTypeReturnsProblemDetails()
    {
        using var content = new StringContent("\"hello\"", System.Text.Encoding.UTF8);
        using var response = await Client.PostAsync(
            "/api/WordCase/convert",
            content);

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
    }
}
