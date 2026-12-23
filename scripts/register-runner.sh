#!/usr/bin/env bash
# Register an unpacked runner with one repository and install it as a systemd
# service. Run it yourself, in your own terminal: it may prompt for your sudo
# password and for a registration token, and the token should never pass
# through an AI assistant's transcript or a file.
#
# Usage: scripts/register-runner.sh [--dry-run] <install-dir> <owner/repo> <label>
#
# The registration token comes from the GitHub CLI when `gh` is logged in with
# admin access to the repository; otherwise you're prompted for it (input is
# hidden). Get one at Settings > Actions > Runners > New self-hosted runner; it
# expires after an hour.
#
# Optional: RUNNER_NAME (default: <short hostname>-<repo>)
set -euo pipefail

dry_run=false
if [[ "${1:-}" == "--dry-run" ]]; then
  dry_run=true
  shift
fi
if [[ $# -ne 3 ]]; then
  echo "usage: $0 [--dry-run] <install-dir> <owner/repo> <label>" >&2
  exit 2
fi
dir=$1
repo=$2
label=$3

if [[ ! "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  echo "Repository must look like owner/name, got '${repo}'." >&2
  exit 2
fi
if [[ ! "$label" =~ ^[A-Za-z0-9_.-]+$ ]]; then
  echo "Label may only contain letters, digits, '.', '_' and '-', got '${label}'." >&2
  exit 2
fi
if [[ "$(id -u)" -eq 0 ]]; then
  echo "Run this as the user the runner will run as, not root (it calls sudo where needed)." >&2
  exit 1
fi
if [[ ! -x "${dir}/config.sh" ]]; then
  echo "${dir} doesn't contain an unpacked runner. Run scripts/install-runner.sh first." >&2
  exit 1
fi

name=${RUNNER_NAME:-"$(hostname -s)-${repo#*/}"}
url="https://github.com/${repo}"

run() {
  if $dry_run; then
    printf 'would run:'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

if $dry_run; then
  token="<registration-token>"
elif command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 &&
  token=$(gh api -X POST "repos/${repo}/actions/runners/registration-token" --jq .token 2>/dev/null) &&
  [[ -n "$token" ]]; then
  echo "Got a registration token from the GitHub CLI."
else
  read -rsp "Registration token for ${repo} (input hidden): " token
  echo
fi
if [[ -z "$token" ]]; then
  echo "No registration token." >&2
  exit 1
fi

cd "$dir"
# Logged lines show the command with the token replaced.
echo "Registering runner '${name}' with label '${label}' for ${url}"
if $dry_run; then
  run ./config.sh --unattended --url "$url" --token "$token" --name "$name" --labels "$label" --work _work --replace
else
  ./config.sh --unattended --url "$url" --token "$token" --name "$name" --labels "$label" --work _work --replace
fi
unset token

# config.sh writes svc.sh when it registers the runner.
if ! $dry_run && [[ ! -x ./svc.sh ]]; then
  echo "Registration didn't create svc.sh; check the output of config.sh above." >&2
  exit 1
fi
echo "Installing and starting the service (sudo)"
run sudo ./svc.sh install "$(id -un)"
run sudo ./svc.sh start
run sudo ./svc.sh status

echo
echo "Done. In ${repo}'s Settings > Actions > Runners, '${name}' should show as Idle."
echo "Point workflows at it with the label '${label}' (see docs/05-connect-repository.md)."
