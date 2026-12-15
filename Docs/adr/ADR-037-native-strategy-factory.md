# ADR-037: Use Strategy and Factory Patterns for Native Conversions

- Status: Accepted
- Scope: `Backend/CaseConversionAPI/CppLib`

## Context

The native library supports multiple text transformations with similar dispatch
requirements but different conversion algorithms. Direct conditional logic in
every caller would increase coupling and make additions error-prone.

## Decision

- Define conversions behind `IStringConversion`.
- Implement each transformation as a concrete strategy.
- Use `StringConversionFactory` to map `ConversionType` values to strategies.
- Use `Client` or `ProcessString` as the dispatcher/context layer.
- Keep conversion-choice validation at the C ABI boundary.

## Consequences

- New conversions require an interface implementation, enum/factory mapping,
  ABI choice mapping, tests, and API documentation.
- Strategy objects are owned by `std::unique_ptr` where factory creation applies.
- Polymorphism remains inside the native engine; the C ABI stays simple.
