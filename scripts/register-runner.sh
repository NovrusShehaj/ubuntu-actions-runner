#!/usr/bin/env bash
# Register an unpacked runner with one repository and install it as a systemd
# service. Run it yourself, in your own terminal: it may prompt for your sudo
# password and for a registration token, and the token should never pass
# through an AI assistant's transcript or a file.
#
# Usage: scripts/register-runner.sh [--dry-run] [--replace] <install-dir> <owner/repo> <label>
#
# An authenticated GitHub CLI must verify that the requested repository is private
# (even for dry-run). The registration token comes from gh when it has admin access;
# otherwise you're prompted for it (input is hidden). Get one at Settings > Actions
# > Runners > New self-hosted runner; it expires after an hour.
# --replace explicitly allows replacing an existing runner with the same name.
#
# Optional: RUNNER_NAME (default: <short hostname>-<repo>)
set -euo pipefail
# Do not expose tokens in shell tracing even if invoked with bash -x.
set +x

dry_run=false
replace=false
usage() {
  echo "usage: $0 [--dry-run] [--replace] <install-dir> <owner/repo> <label>" >&2
  exit 2
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    --replace) replace=true; shift ;;
    --) shift; break ;;
    -*) usage ;;
    *) break ;;
  esac
done
if [[ $# -ne 3 ]]; then
  usage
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

# --replace authorizes a same-name GitHub registration, not removal or
# overwrite of a local installation. Leave any existing credentials intact.
verify_unconfigured_directory() {
  local marker
  for marker in .runner .credentials .credentials_rsaparams .service; do
    if [[ -e "${dir}/${marker}" || -L "${dir}/${marker}" ]]; then
      echo "Existing local runner configuration detected (${marker}); registration refused. Use a fresh directory or follow the intentional removal procedure." >&2
      return 1
    fi
  done
}
verify_unconfigured_directory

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

# Fail closed before any registration token request/prompt. Both visibility
# fields must explicitly prove private (not public/internal), and the returned
# full name must match the target rather than a renamed/transferred repository.
# Pin the API host to the same github.com host that config.sh will use.
expected_repo=$(printf '%s' "$repo" | LC_ALL=C tr '[:upper:]' '[:lower:]')
verify_private_repository() {
  local verified_repo
  if ! command -v gh >/dev/null 2>&1 ||
    ! verified_repo=$(gh api --hostname github.com --method GET "repos/${repo}" \
      --jq 'if .private == true and .visibility == "private" then (.full_name | ascii_downcase) else empty end' 2>/dev/null); then
    echo "Cannot verify repository visibility. Install and authenticate gh for github.com with access to this repository; registration refused." >&2
    return 1
  fi
  if [[ "$verified_repo" != "$expected_repo" ]]; then
    echo "Repository is not verified as private (public, internal, unknown or mismatched repository); registration refused." >&2
    return 1
  fi
}

verify_private_repository

if $dry_run; then
  token="<registration-token>"
elif token=$(gh api --hostname github.com --method POST "repos/${repo}/actions/runners/registration-token" \
  --jq '.token | select(type == "string" and length > 0)' 2>/dev/null) &&
  [[ -n "$token" ]]; then
  echo "Got a registration token from the GitHub CLI."
else
  # Metadata access alone may not grant registration-token access. Manual
  # token input remains supported only after the privacy check succeeds.
  if ! read -rsp "Registration token for ${repo} (input hidden): " token; then
    echo >&2
    echo "No registration token." >&2
    exit 1
  fi
  echo
fi
if [[ -z "$token" ]]; then
  echo "No registration token." >&2
  exit 1
fi

# A manual prompt can take time; recheck the current metadata immediately
# before any real configuration to catch a repository changing visibility.
if ! $dry_run; then
  verify_private_repository
  verify_unconfigured_directory
fi

cd "$dir"
config_args=(--unattended --url "$url" --token "$token" --name "$name" --labels "$label" --work _work)
if $replace; then
  echo "Explicit --replace requested: an existing runner with this name may be replaced."
  config_args+=(--replace)
fi
echo "Registering runner '${name}' with label '${label}' for ${url}"
run ./config.sh "${config_args[@]}"
unset token config_args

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
if $dry_run; then
  echo "Dry-run complete. No registration token requested; no runner or service changed."
else
  echo "Done. In ${repo}'s Settings > Actions > Runners, '${name}' should show as Idle."
  echo "Point workflows at it with the label '${label}' (see docs/05-connect-repository.md)."
fi
