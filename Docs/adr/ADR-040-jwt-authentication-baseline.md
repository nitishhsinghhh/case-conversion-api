# ADR-040: Use JWT Bearer Authentication with a Removable Demo Credential Model

- Status: Accepted with security risk
- Scope: `Backend/CaseConversionAPI/DotNetAPI`

## Context

The API uses JWT bearer authentication and an authentication endpoint for demo
and integration scenarios. The current implementation also contains a development
credential and a hard-coded symmetric signing key.

## Decision

- Use HMAC-SHA256 symmetric JWT signing and validation.
- Validate issuer, audience, lifetime, and signing key.
- Return short-lived tokens with a 2-hour lifetime.
- Keep the conversion endpoint available by policy in the current implementation.
- Treat the demo login and hard-coded key as placeholders, not production secrets.

## Security Requirement

Before production use:

- Move signing material to configuration or a managed secret provider.
- Replace demo credentials with a real identity provider or validated credential store.
- Enforce appropriate endpoint authorization.
- Add issuer, audience, key rotation, and secret-expiration configuration.
- Remove or disable demo authentication in production environments.
