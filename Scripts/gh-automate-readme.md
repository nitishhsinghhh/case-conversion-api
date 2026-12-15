# GitHub Workflow Automation Framework

A Bash-based Git and GitHub CLI automation framework for managing the pull request lifecycle, from feature-branch preparation and commit creation to CI/CD verification, controlled squash merging, and local repository synchronization.

The framework provides a structured developer workflow with explicit approval gates, non-destructive Git operations, automated status-check monitoring, and compliance with repository branch-protection policies.

---

## Table of Contents

1. [Overview](#overview)
2. [Design Objectives](#design-objectives)
3. [Architecture](#architecture)
4. [Core Capabilities](#core-capabilities)
5. [Prerequisites](#prerequisites)
6. [Installation](#installation)
7. [Usage](#usage)
8. [Pull Request Lifecycle](#pull-request-lifecycle)
9. [CI/CD Verification](#cicd-verification)
10. [Safety and Governance](#safety-and-governance)
11. [Configuration](#configuration)
12. [Error Handling](#error-handling)
13. [Troubleshooting](#troubleshooting)
14. [Limitations](#limitations)
15. [Version History](#version-history)

---

## 1. Overview

`gh-automate.sh` automates repetitive Git operations and GitHub pull request management through a sequential, controlled execution pipeline.

It integrates:

- Git for local repository and branch management.
- GitHub CLI (`gh`) for authentication, pull request operations, and CI/CD status monitoring.
- Bash for workflow orchestration, validation, logging, and error handling.

The automation follows a fail-safe execution model: operations that could modify repository state or merge code require explicit confirmation, while failed validation and unsuccessful CI checks stop the workflow.

### Key objectives

- Standardize feature-branch development workflows.
- Reduce repetitive Git and GitHub CLI operations.
- Automate pull request creation and tracking.
- Monitor GitHub Actions and repository status checks.
- Require explicit authorization before committing and merging.
- Respect repository branch protection and review requirements.
- Synchronize the local default branch after successful merges.

---

## 2. Design Objectives

The framework follows five engineering principles.

| Principle | Implementation |
|---|---|
| Fail-safe execution | Strict Bash mode and explicit error handling |
| Controlled mutation | User confirmation before staging, committing, and merging |
| Non-destructive synchronization | Standard Git push without automatic force-push |
| CI/CD enforcement | Stop execution when checks fail or cannot be verified |
| Governance compliance | GitHub repository policies remain authoritative |

The workflow deliberately separates automation from authorization. It can coordinate operations, but it does not replace code review, required approvals, or repository governance.

---

## 3. Architecture

The automation is organized as a sequential lifecycle orchestrator.

```mermaid
flowchart TD
    A["Start Automation"] --> B["Validate Arguments"]
    B --> C["Validate Dependencies"]
    C --> D["Validate GitHub Authentication"]
    D --> E["Validate Repository and Remote"]
    E --> F["Prepare Feature Branch"]
    F --> G["Review and Stage Changes"]
    G --> H["Commit Approval Gate"]
    H --> I["Create Commit"]
    I --> J["Fetch Remote References"]
    J --> K["Synchronize Feature Branch"]
    K --> L["Create or Identify Pull Request"]
    L --> M["Validate PR State"]
    M --> N["Monitor CI/CD Checks"]
    N --> O{"Checks Passed?"}
    O -->|No| P["Stop Workflow"]
    O -->|Yes| Q["Manual Merge Approval"]
    Q --> R["Squash Merge"]
    R --> S["Synchronize Default Branch"]
    S --> T["Workflow Complete"]
```

### Execution layers

**1. Validation layer**

Checks command-line arguments, required dependencies, Git repository context, authentication, and remote configuration.

**2. Git orchestration layer**

Manages feature branches, stages changes, creates commits, fetches remote references, and pushes the feature branch.

**3. GitHub integration layer**

Uses GitHub CLI to identify or create pull requests, inspect pull request state, and retrieve check results.

**4. Verification layer**

Monitors status checks and stops when verification fails or cannot be completed.

**5. Merge and synchronization layer**

Requires explicit merge authorization, performs a squash merge, and updates the local default branch using fast-forward-only synchronization.

---

## 4. Core Capabilities

### Branch lifecycle management

- Validates Git branch names.
- Prevents direct execution from the `main` or `master` branch.
- Creates a feature branch when it does not exist locally.
- Checks out an existing local feature branch.
- Fetches remote references before synchronization.
- Uses normal Git push operations without automatic force-pushing.

### Commit orchestration

- Displays the current working-tree status.
- Requests confirmation before staging repository changes.
- Displays the staged change summary.
- Requests confirmation before creating a commit.
- Reuses the current branch commit when no staged changes exist.

### Pull request management

- Checks for an existing pull request associated with the branch.
- Creates a pull request when one does not already exist.
- Targets the repository's configured default branch.
- Retrieves the pull request number and URL.
- Validates that the pull request is open and not a draft.

### CI/CD monitoring

- Waits for GitHub status checks to become available.
- Retries check discovery within a configured time window.
- Streams check execution through GitHub CLI.
- Validates reported check results.
- Stops the workflow when checks fail or cannot be verified.

### Controlled merge execution

- Displays the pull request URL before merging.
- Requires an explicit `merge` confirmation.
- Performs a squash merge.
- Requests remote branch deletion through GitHub CLI.
- Leaves repository branch-protection and review policies in force.

### Local repository synchronization

- Fetches updated remote references.
- Checks out the repository's configured default branch.
- Uses `git pull --ff-only` to avoid automatic merge commits.
- Reports synchronization failures instead of silently reconciling divergent history.

---

## 5. Prerequisites

The following tools are required.

| Dependency | Purpose |
|---|---|
| Git | Repository and branch management |
| GitHub CLI (`gh`) | Pull request and CI/CD integration |
| Bash | Workflow execution |
| GitHub authentication | Authorized access to repository operations |

### Verify dependencies

```bash
git --version
gh --version
bash --version
```

### Authenticate GitHub CLI

```bash
gh auth login
```

Verify the authentication session:

```bash
gh auth status
```

The authenticated GitHub account must have sufficient repository permissions to create pull requests and perform the requested merge operation.

---

## 6. Installation

Place the script in the repository's automation directory.

Example:

```text
Repository/
├── Backend/
├── Frontend/
├── Docs/
├── Scripts/
│   └── gh-automate.sh
├── README.md
└── .gitignore
```

Grant execution permission:

```bash
chmod +x Scripts/gh-automate.sh
```

Verify the script:

```bash
bash -n Scripts/gh-automate.sh
```

This checks Bash syntax without executing the workflow.

---

## 7. Usage

### Command syntax

```bash
./Scripts/gh-automate.sh <branch-name> <commit-message>
```

### Example

```bash
./Scripts/gh-automate.sh \
    feature/platform-modernization \
    "refactor: modernize platform orchestration"
```

### Execution behavior

The script requests confirmation at important mutation boundaries.

| Operation | Confirmation |
|---|---|
| Stage repository changes | Type `stage` |
| Create commit | Type `commit` |
| Execute squash merge | Type `merge` |

Any other response cancels the corresponding operation.

### Example terminal output

```text
[INFO] Starting GitHub PR automation framework v2.0.
[SUCCESS] Required dependencies validated.
[SUCCESS] GitHub authentication and remote validated.
[INFO] Preparing feature branch.
[INFO] Reviewing working-tree changes.
[INFO] Staging changes.
[INFO] Creating commit.
[INFO] Fetching remote references.
[INFO] Pushing feature branch.
[INFO] Creating or identifying pull request.
[INFO] Waiting for GitHub status checks.
[INFO] Streaming CI/CD results.
[SUCCESS] All reported checks passed or were skipped.
[INFO] Waiting for merge authorization.
[INFO] Executing squash merge.
[SUCCESS] Pull request merged successfully.
[INFO] Synchronizing local default branch.
[SUCCESS] Local default branch synchronized.
```

*Illustrative output; actual messages and execution results depend on repository state.*

---

## 8. Pull Request Lifecycle

The framework executes the following stages.

### Stage 1 — Environment validation

Validates:

- Required command-line arguments.
- Git and GitHub CLI availability.
- Current Git repository.
- GitHub authentication.
- `origin` remote configuration.
- Repository default branch.

### Stage 2 — Feature branch preparation

The script checks whether the requested branch exists locally.

If it exists, the script checks it out. Otherwise, it creates a new branch.

Direct execution from `main` or `master` is rejected.

### Stage 3 — Change staging and commit

The working-tree status is displayed before staging.

After user authorization, the script stages changes and displays a summary.

A second confirmation is required before creating a commit.

### Stage 4 — Remote synchronization

The framework fetches remote references and checks the relationship between local and remote branch history.

It uses a normal push operation:

```bash
git push --set-upstream origin "$BRANCH"
```

It does not automatically force-push or overwrite remote history.

### Stage 5 — Pull request creation

The script identifies an existing pull request or creates a new one.

The repository's configured default branch is used as the pull request target.

### Stage 6 — Pull request validation

The script checks:

- Pull request state.
- Draft status.
- Pull request number and URL.

Only an open, non-draft pull request proceeds to CI/CD verification.

### Stage 7 — CI/CD verification

The framework waits for status checks, monitors their execution, and validates the reported results.

An unsuccessful or interrupted verification stops the workflow.

### Stage 8 — Merge authorization

The pull request URL is displayed for review.

The user must explicitly type:

```text
merge
```

### Stage 9 — Squash merge

The framework executes:

```bash
gh pr merge "$PR_NUMBER" --squash --delete-branch
```

GitHub remains responsible for enforcing required reviews, status checks, permissions, and branch protection.

### Stage 10 — Default branch synchronization

After a successful merge:

```bash
git fetch origin
git switch "$DEFAULT_BRANCH"
git pull --ff-only origin "$DEFAULT_BRANCH"
```

This updates the local default branch without automatically creating a merge commit.

---

## 9. CI/CD Verification

The framework uses GitHub CLI to monitor pull request checks.

The check-discovery configuration is:

```bash
MAX_CHECK_RETRIES=12
CHECK_RETRY_INTERVAL=10
```

The maximum discovery window is approximately two minutes, excluding command execution time.

The framework then invokes:

```bash
gh pr checks "$PR_NUMBER" --watch
```

After monitoring, it evaluates the reported check buckets.

The workflow accepts checks reported as:

- `pass`
- `skipping`

Other results prevent automatic continuation.

**Important:** A skipped check is not equivalent to a successful test execution. Repository owners should configure required status checks and branch protection appropriately. The script's local check evaluation is not a substitute for GitHub's authoritative merge-policy enforcement.

---

## 10. Safety and Governance

The framework is designed around controlled repository operations.

### Non-destructive Git operations

The script avoids automatic force-pushing:

```bash
git push --set-upstream origin "$BRANCH"
```

If remote history has diverged, execution stops so the developer can investigate and resolve the situation.

### Explicit approval gates

Staging, committing, and merging require user confirmation.

This prevents the automation from treating every local change as automatically approved.

### CI/CD fail-safe behavior

The workflow stops when:

- CI checks cannot be discovered.
- CI monitoring fails.
- Required verification is unsuccessful.
- The pull request is closed.
- The pull request is still a draft.

### Branch protection compliance

The merge operation does not use administrative bypass flags.

```bash
gh pr merge "$PR_NUMBER" --squash --delete-branch
```

Required reviews, branch protection, and repository permissions remain under GitHub's control.

### Default branch safety

The final synchronization uses fast-forward-only behavior:

```bash
git pull --ff-only origin "$DEFAULT_BRANCH"
```

If local and remote histories cannot be reconciled through a fast-forward, the script stops.

---

## 11. Configuration

The primary execution settings are defined near the beginning of the script.

| Setting | Default | Description |
|---|---:|---|
| `VERSION` | `2.0` | Framework version |
| `MAX_CHECK_RETRIES` | `12` | Maximum status-check discovery attempts |
| `CHECK_RETRY_INTERVAL` | `10` seconds | Delay between discovery attempts |

The retry window can be adjusted according to repository workflow initialization time.

The repository's default branch is resolved dynamically through GitHub CLI rather than hard-coded to `main`.

---

## 12. Error Handling

The framework enables strict Bash execution:

```bash
set -Eeuo pipefail
```

This provides:

- Failure propagation for unsuccessful commands.
- Detection of unset variables.
- Pipeline failure visibility.
- Error reporting through an execution trap.

The `die()` function provides a consistent failure path.

Example:

```bash
die "GitHub authentication failed. Run: gh auth login"
```

The workflow intentionally stops rather than attempting potentially destructive automatic recovery.

---

## 13. Troubleshooting

| Problem | Possible cause | Resolution |
|---|---|---|
| Git not found | Git is missing from `PATH` | Install Git and verify `git --version` |
| GitHub authentication failed | Expired or missing CLI session | Run `gh auth login` |
| Remote not configured | Missing `origin` | Configure the repository remote |
| Invalid branch name | Branch violates Git reference rules | Use a valid feature branch name |
| Push rejected | Remote branch history diverged or permissions are insufficient | Fetch and inspect branch history; resolve manually |
| No CI checks detected | Workflows have not started or no checks were registered | Inspect the PR's Actions and checks tabs |
| CI verification failed | One or more checks failed or monitoring was interrupted | Review failed checks and rerun where appropriate |
| Merge rejected | Required reviews, permissions, or branch protection are not satisfied | Resolve repository policy requirements |
| Fast-forward synchronization failed | Local default branch has diverged | Inspect local changes and remote history before reconciling |

Useful diagnostic commands:

```bash
git status
git branch -vv
git log --oneline --graph --decorate -15
git fetch origin
gh pr view
gh pr checks
```

---

## 14. Limitations

The framework automates a defined pull request lifecycle, but it does not replace developer judgment or repository governance.

Current limitations include:

1. **Interactive execution:** The workflow requires terminal input and is intended for an interactive developer environment.
2. **Local branch assumptions:** Branch synchronization requires local and remote histories to be compatible.
3. **CI visibility:** The framework can monitor checks exposed through GitHub CLI but cannot independently establish the correctness of the test suite.
4. **Review governance:** Human review and repository policies remain external requirements.
5. **Merge permissions:** Successful merging depends on the authenticated account's repository permissions.
6. **Post-merge synchronization:** Local synchronization can fail if the working tree or branch history prevents a safe fast-forward.
7. **Repository-wide staging:** `git add -A` stages all non-ignored changes. Developers should inspect the working tree and staged summary before confirming.

The framework should be tested in a non-critical repository before being adopted in a production development workflow.

---

## 15. Version History

| Version | Date | Changes |
|---|---|---|
| 1.0 | 2026-04-14 | Initial automation workflow |
| 1.1 | 2026-05-09 | Added architecture synchronization checks |
| 1.2 | 2026-05-09 | Added manual approval gate |
| 1.3 | 2026-05-09 | Added browser PR monitoring |
| 1.4 | 2026-05-09 | Added GitHub checks tracking |
| 1.5 | 2026-05-09 | Added structured logging |
| 1.6 | 2026-05-09 | Added authentication and dependency checks |
| 1.7 | 2026-05-21 | Added retry and API resilience |
| 1.8 | 2026-05-30 | Standardized header and lifecycle documentation |
| 2.0 | 2026-12-15 | Redesigned execution flow with explicit approval gates, non-force-push synchronization, CI verification, and branch-protection compliance |

---

## Engineering Philosophy

The objective of workflow automation is not simply to reduce the number of commands a developer types.

It is to make routine engineering operations predictable, observable, repeatable, and safe.

`gh-automate.sh` applies that principle to the GitHub pull request lifecycle by combining automation with explicit authorization and repository-level governance.

**Automation should accelerate engineering decisions without silently taking ownership of them.**

---

**License:** Apache License 2.0  
**Author:** Nitish Singh  
**GitHub:** [nitishhsinghhh](https://github.com/nitishhsinghhh)
