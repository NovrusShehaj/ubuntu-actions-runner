#!/usr/bin/env bash
# Download the GitHub Actions runner into a new, empty directory and verify its
# SHA-256 checksum before unpacking it. Doesn't register or start anything.
#
# Usage: scripts/install-runner.sh <install-dir>
#
# Optional environment variables:
#   RUNNER_VERSION  e.g. 2.321.0 (default: the latest release)
#   RUNNER_SHA256   the expected checksum (default: read from that release's
#                   notes; otherwise copy it from the repository's
#                   Settings > Actions > Runners > New self-hosted runner page)
set -euo pipefail

dir=${1:?"usage: $0 <install-dir>"}

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Run this as the user the runner will run as, not root." >&2
  exit 1
fi

case "$(uname -m)" in
  x86_64) arch=x64 ;;
  aarch64) arch=arm64 ;;
  *)
    echo "No runner build for $(uname -m)." >&2
    exit 1
    ;;
esac

api=https://api.github.com/repos/actions/runner/releases
if [[ -z "${RUNNER_VERSION:-}" ]]; then
  RUNNER_VERSION=$(curl -fsSL "${api}/latest" | jq -r '.tag_name')
  RUNNER_VERSION=${RUNNER_VERSION#v}
fi
if [[ ! "$RUNNER_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Couldn't determine the runner version (got '${RUNNER_VERSION}'). Set RUNNER_VERSION." >&2
  exit 1
fi
asset="actions-runner-linux-${arch}-${RUNNER_VERSION}.tar.gz"

if [[ -z "${RUNNER_SHA256:-}" ]]; then
  # Each release's notes list every asset's hash between BEGIN/END SHA markers.
  RUNNER_SHA256=$(curl -fsSL "${api}/tags/v${RUNNER_VERSION}" | jq -r '.body // ""' |
    sed -n "s/.*<!-- BEGIN SHA linux-${arch} -->\([0-9a-f]\{64\}\)<!-- END SHA linux-${arch} -->.*/\1/p" |
    head -n 1) || true
fi
if [[ ! "${RUNNER_SHA256:-}" =~ ^[0-9a-f]{64}$ ]]; then
  echo "No SHA-256 checksum found for ${asset}." >&2
  echo "Copy it from Settings > Actions > Runners > New self-hosted runner and set RUNNER_SHA256." >&2
  exit 1
fi

mkdir -p "$dir"
if [[ -n "$(ls -A "$dir")" ]]; then
  echo "${dir} isn't empty. Use a new directory for each runner." >&2
  exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "Downloading ${asset}"
curl -fsSL -o "${tmp}/${asset}" "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/${asset}"
if ! echo "${RUNNER_SHA256}  ${tmp}/${asset}" | sha256sum -c --quiet -; then
  echo "Checksum mismatch for ${asset}: nothing was unpacked." >&2
  exit 1
fi
tar -xzf "${tmp}/${asset}" -C "$dir"

echo "Runner ${RUNNER_VERSION} unpacked in ${dir} (checksum verified)."
echo "Next: sudo ${dir}/bin/installdependencies.sh"
echo "Then, in your own terminal: scripts/register-runner.sh ${dir} <owner/repo> <label>"
