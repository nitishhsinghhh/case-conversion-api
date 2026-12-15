
#!/bin/bash
#*********************************************************************/
# SYSTEM      : GitHub Workflow Automation Framework
# SUBSYSTEM    : Pull Request Lifecycle Orchestrator
# COMPONENT   : gh-automate
# VERSION     : 2.0
#
# DESCRIPTION : Automates Git branch preparation, commit orchestration,
#               GitHub Pull Request creation, CI monitoring, optional
#               squash merging, and local branch synchronization.
#
# FEATURES    :
#               * Branch creation and checkout
#               * Interactive staging and commit management
#               * Remote branch synchronization
#               * GitHub Pull Request creation and tracking
#               * CI/CD monitoring via GitHub CLI
#               * Interactive squash merge
#               * Default branch synchronization
#               * Read-only dry-run execution mode
#
# DRY-RUN     : --dry-run previews the workflow without changing Git
#               state or performing GitHub mutations.
#
# LICENSE     : Apache License, Version 2.0
# AUTHOR      : Nitish Singh (nitishhsinghhh)
#*********************************************************************/

set -euo pipefail

VERSION="1.9"
DRY_RUN=false

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

log_info() {
    printf '%b\n' "${BLUE}[$(timestamp)] [INFO]${NC} $1"
}

log_warn() {
    printf '%b\n' "${YELLOW}[$(timestamp)] [WARN]${NC} $1"
}

log_error() {
    printf '%b\n' "${RED}[$(timestamp)] [ERROR]${NC} $1" >&2
}

log_success() {
    printf '%b\n' "${GREEN}[$(timestamp)] [SUCCESS]${NC} $1"
}

usage() {
    cat <<EOF
GitHub Workflow Automation Framework v${VERSION}

Usage:
  ./Scripts/gh-automate.sh [--dry-run] <branch-name> <pr-title>

Options:
  --dry-run    Preview the workflow without making changes.
  --help       Display this help message.

Examples:
  ./Scripts/gh-automate.sh --dry-run \\
    feature/example \\
    "feat: add example"

  ./Scripts/gh-automate.sh \\
    feature/example \\
    "feat: add example"
EOF
}

#*********************************************************************/
# Argument Validation
#*********************************************************************/

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
    shift
fi

if [[ $# -ne 2 ]]; then
    log_error "Invalid arguments."
    usage
    exit 1
fi

BRANCH="$1"
MESSAGE="$2"

if [[ -z "$BRANCH" || -z "$MESSAGE" ]]; then
    log_error "Branch name and PR title cannot be empty."
    exit 1
fi

if ! git check-ref-format --branch "$BRANCH" >/dev/null 2>&1; then
    log_error "Invalid Git branch name: $BRANCH"
    exit 1
fi

#*********************************************************************/
# Dependency Validation
#*********************************************************************/

log_info "Validating required dependencies..."

for dependency in git gh; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
        log_error "$dependency is not installed or unavailable in PATH."
        exit 1
    fi
done

if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
    log_error "Current directory is not a Git repository."
    exit 1
fi

log_success "Required dependencies detected."

#*********************************************************************/
# GitHub Authentication
#*********************************************************************/

log_info "Validating GitHub CLI authentication..."

if ! gh auth status >/dev/null 2>&1; then
    log_error "GitHub CLI authentication failed."
    log_error "Run: gh auth login"
    exit 1
fi

log_success "GitHub CLI authentication verified."

#*********************************************************************/
# Remote Validation
#*********************************************************************/

if ! git remote get-url origin >/dev/null 2>&1; then
    log_error "Git remote 'origin' is not configured."
    exit 1
fi

log_success "Git remote configuration verified."

#*********************************************************************/
# Workflow Information
#*********************************************************************/

CURRENT_BRANCH="$(git branch --show-current)"

log_info "Starting GitHub PR workflow."
log_info "Version: $VERSION"
log_info "Current branch: ${CURRENT_BRANCH:-DETACHED}"
log_info "Target branch: $BRANCH"
log_info "PR title: $MESSAGE"

#*********************************************************************/
# Dry-Run Execution
#*********************************************************************/

if [[ "$DRY_RUN" == true ]]; then
    echo
    log_warn "DRY-RUN MODE ENABLED"
    log_warn "No repository or GitHub changes will be performed."
    echo

    log_info "Checking current working tree..."
    git status --short

    log_info "Previewing unstaged changes..."
    git diff --stat

    log_info "Previewing staged changes..."
    git diff --cached --stat

    log_info "Checking untracked files..."
    git ls-files --others --exclude-standard

    echo
    log_info "Planned workflow:"
    echo "  1. Checkout or create branch: $BRANCH"
    echo "  2. Stage selected working-tree changes."
    echo "  3. Create commit: $MESSAGE"
    echo "  4. Push branch to origin."
    echo "  5. Create or locate GitHub Pull Request."
    echo "  6. Monitor GitHub Actions and required checks."
    echo "  7. Request interactive squash-merge approval."
    echo "  8. Synchronize the repository default branch."

    echo
    log_success "Dry-run completed successfully."
    log_success "No Git or GitHub mutations were performed."
    exit 0
fi

#*********************************************************************/
# 1. Branch Preparation
#*********************************************************************/

echo
log_info "Preparing feature branch..."

if [[ "$CURRENT_BRANCH" == "$BRANCH" ]]; then
    log_info "Already on target branch: $BRANCH"

elif git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    log_info "Switching to existing branch: $BRANCH"
    git switch "$BRANCH"

else
    log_info "Creating feature branch: $BRANCH"
    git switch -c "$BRANCH"
fi

#*********************************************************************/
# 2. Staging and Commit
#*********************************************************************/

echo
log_info "Current working-tree changes:"
git status --short

echo
log_warn "The following operation stages ALL working-tree changes."
log_warn "Review the status above, including unrelated files."

read -r -p "Type STAGE to continue: " STAGE_CONFIRMATION

if [[ "$STAGE_CONFIRMATION" != "STAGE" ]]; then
    log_warn "Staging cancelled."
    exit 0
fi

git add --all

if ! git diff --cached --quiet; then
    echo
    log_info "Staged changes:"
    git diff --cached --stat

    read -r -p "Type COMMIT to create the commit: " COMMIT_CONFIRMATION

    if [[ "$COMMIT_CONFIRMATION" != "COMMIT" ]]; then
        log_warn "Commit cancelled. Staged changes have been retained."
        exit 0
    fi

    git commit -m "$MESSAGE"
else
    log_warn "No staged changes available for commit."
fi

#*********************************************************************/
# 3. Push and Pull Request Creation
#*********************************************************************/

echo
log_info "Pushing feature branch..."

git push --set-upstream origin "$BRANCH"

log_info "Checking for an existing Pull Request..."

PR_URL="$(gh pr view "$BRANCH" --json url --jq '.url' 2>/dev/null || true)"

if [[ -z "$PR_URL" ]]; then
    log_info "Creating GitHub Pull Request..."

    PR_BODY=$(cat <<EOF
## Summary

Introduce a Bash-based Git and GitHub CLI automation utility for
coordinating the pull request lifecycle.

## Key Changes

- Add Scripts/gh-automate.sh.
- Automate feature-branch preparation and commit orchestration.
- Integrate GitHub CLI for pull request creation and check monitoring.
- Support interactive squash-merge orchestration.
- Synchronize the repository default branch after merging.
- Include a read-only dry-run mode.

## Validation

- Bash syntax validation using bash -n.
- Git whitespace validation using git diff --check.
- Executable permission verification.
- Dry-run workflow validation.

## Notes

The dry-run mode previews the workflow without performing Git or
GitHub mutations. Merge execution requires successful CI checks and
explicit interactive approval.
EOF
)

    PR_URL="$(gh pr create \
        --base "$(gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name')" \
        --head "$BRANCH" \
        --title "$MESSAGE" \
        --body "$PR_BODY")"
else
    log_info "Existing Pull Request found: $PR_URL"
fi

PR_NUMBER="$(gh pr view "$BRANCH" --json number --jq '.number')"

log_success "Pull Request available: $PR_URL (#$PR_NUMBER)"

#*********************************************************************/
# 4. CI/CD Verification
#*********************************************************************/

echo
log_info "Monitoring Pull Request checks..."

if ! gh pr checks "$PR_NUMBER" --watch; then
    log_error "CI checks failed or could not be verified."
    log_error "Merge operation will not proceed."
    exit 1
fi

log_success "Pull Request checks completed successfully."

#*********************************************************************/
# 5. Interactive Merge Approval
#*********************************************************************/

echo
log_info "Pull Request is ready for review."
log_info "Merge strategy: Squash"

read -r -p "Type MERGE to approve squash merge: " MERGE_CONFIRMATION

if [[ "$MERGE_CONFIRMATION" != "MERGE" ]]; then
    log_warn "Merge cancelled. Pull Request remains open."
    exit 0
fi

#*********************************************************************/
# 6. Squash Merge
#*********************************************************************/

log_info "Executing squash merge..."

gh pr merge "$PR_NUMBER" \
    --squash \
    --delete-branch

log_success "Pull Request merged successfully."

#*********************************************************************/
# 7. Default Branch Synchronization
#*********************************************************************/

log_info "Resolving repository default branch..."

DEFAULT_BRANCH="$(gh repo view \
    --json defaultBranchRef \
    --jq '.defaultBranchRef.name')"

if [[ -z "$DEFAULT_BRANCH" ]]; then
    log_error "Unable to determine repository default branch."
    exit 1
fi

log_info "Synchronizing local branch: $DEFAULT_BRANCH"

git fetch origin "$DEFAULT_BRANCH"
git switch "$DEFAULT_BRANCH"
git pull --ff-only origin "$DEFAULT_BRANCH"

log_success "Workflow completed successfully."
log_success "Local repository synchronized with origin/$DEFAULT_BRANCH."
