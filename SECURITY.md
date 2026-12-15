# Security Policy

## Supported Versions

Security fixes are provided for the latest maintained version of `case-conversion-api` and its active development branch.

| Version | Security Updates |
| --- | --- |
| Latest release | Supported |
| `main` | Supported |
| Older releases | Not guaranteed |

Users should upgrade to the latest supported release before reporting issues that may already have been addressed.

## Reporting a Vulnerability

We take security vulnerabilities in the native interop layer, API gateway, build infrastructure, and deployment pipeline seriously.

**Do not disclose suspected vulnerabilities through public GitHub issues, pull requests, or discussions.**

Report vulnerabilities privately by emailing:

**me.singhnitish@yandex.com**

Use the subject:

`[SECURITY] <Brief vulnerability description>`

### Information to Include

Please provide as much of the following information as possible:

- A clear description of the suspected vulnerability and its potential impact.
- The affected component, version, commit, or release.
- The operating system, runtime, and relevant environment details.
- Reproduction steps or a minimal proof of concept.
- Relevant logs, stack traces, or sanitized diagnostic output.
- Any suggested mitigation, if known.

Please avoid including real credentials, personal information, production data, or other sensitive information in vulnerability reports.

## Response and Disclosure Process

We aim to follow this process:

| Stage | Target |
| --- | --- |
| Initial acknowledgment | Within 3 business days |
| Initial triage | Within 7 business days |
| Remediation planning | Based on severity and complexity |
| Public disclosure | Coordinated with the reporter after a fix or mitigation is available |

These are response targets, not guaranteed resolution deadlines.

We will make reasonable efforts to keep the reporter informed about triage, remediation progress, and disclosure decisions.

## Responsible Disclosure Guidelines

To protect users and maintain service integrity, security researchers are requested to:

- Make a good-faith effort to avoid service disruption and data exposure.
- Test only systems and environments they own or are explicitly authorized to assess.
- Avoid accessing, modifying, deleting, or retaining data belonging to other users.
- Avoid denial-of-service testing, destructive testing, and social engineering.
- Avoid publicly disclosing vulnerability details before coordinated disclosure.
- Stop testing and report the issue if sensitive information is encountered.

We appreciate responsible security research and will not pursue legal action against good-faith research that follows this policy, to the extent permitted by applicable law.

## Scope

The following project components are within the intended scope of vulnerability reports:

- C++ native conversion engine and memory-management boundaries.
- Native library loading and .NET interoperability.
- API authentication, authorization, input validation, and request handling.
- Frontend-to-backend communication and API exposure.
- Docker images, container configuration, and deployment boundaries.
- GitHub Actions workflows, dependency management, and release automation.
- Build, packaging, and artifact integrity.

Issues in third-party dependencies may be reported when their impact on this project can be demonstrated.

## Security Architecture and Engineering Controls

The project incorporates security-oriented engineering practices, including:

- **Static Analysis:** CodeQL and other configured analysis tools are used to identify potential security defects.
- **Native Interoperability:** Explicit ABI contracts and buffer validation are used to reduce risks at managed/unmanaged boundaries.
- **Input Constraints:** Request-size limits are applied to help prevent excessive resource consumption.
- **Memory Management:** Defined ownership and lifecycle contracts are used to reduce memory-safety and resource-management defects.
- **CI/CD Security:** Workflow permissions, dependency pinning, and automated validation are used to strengthen the software supply chain.

These controls are defense-in-depth measures. They do not guarantee that the application is free from vulnerabilities.

## Security Updates

Confirmed vulnerabilities will be assessed according to their severity, exploitability, affected components, and potential impact.

Where appropriate, fixes will be delivered through:

- A patched release.
- A security-focused pull request.
- Updated dependency or deployment configuration.
- Documented mitigation guidance.

Security fixes may be accompanied by release notes or advisories when public disclosure is appropriate.

## Contact

For security-related matters, contact:

**Project Maintainer:** Nitish Singh  
**Email:** me.singhnitish@yandex.com  
**Repository:** [case-conversion-api](https://github.com/nitishhsinghhh/case-conversion-api)
