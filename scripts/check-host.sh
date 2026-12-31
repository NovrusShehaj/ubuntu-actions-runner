#!/usr/bin/env bash
# Read-only checks for a machine that hosts a GitHub Actions self-hosted runner.
# Changes nothing. Exits non-zero if any check fails (warnings don't).
#
# Usage: scripts/check-host.sh
set -uo pipefail

failures=0
warnings=0
pass() { printf 'PASS  %s\n' "$*"; }
warn() { printf 'WARN  %s\n' "$*"; warnings=$((warnings + 1)); }
fail() { printf 'FAIL  %s\n' "$*"; failures=$((failures + 1)); }

# Ubuntu LTS: actions/setup-python only ships Python builds for the Ubuntu
# releases GitHub's own runners use.
if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
fi
case "${ID:-}-${VERSION_ID:-}" in
  ubuntu-22.04 | ubuntu-24.04) pass "OS: ${PRETTY_NAME}" ;;
  ubuntu-*) warn "OS: ${PRETTY_NAME:-unknown} is not 22.04 or 24.04 LTS; actions/setup-python may have no Python builds for it" ;;
  *) fail "OS: ${PRETTY_NAME:-unknown} is not Ubuntu" ;;
esac

case "$(uname -m)" in
  x86_64 | aarch64) pass "Architecture: $(uname -m)" ;;
  *) fail "Architecture: $(uname -m) has no runner build (needs x86_64 or aarch64)" ;;
esac

cpus=$(nproc)
if ((cpus >= 2)); then pass "CPUs: ${cpus}"; else warn "CPUs: ${cpus} (2 or more recommended)"; fi

mem_gb=$(awk '/^MemTotal:/ {printf "%d", $2 / 1024 / 1024}' /proc/meminfo)
if ((mem_gb >= 8)); then
  pass "Memory: ${mem_gb} GB"
elif ((mem_gb >= 4)); then
  warn "Memory: ${mem_gb} GB (8 GB recommended for builds plus a database container)"
else
  fail "Memory: ${mem_gb} GB (at least 4 GB needed)"
fi

disk_gb=$(df -BG --output=avail "${HOME}" | tail -1 | tr -dc '0-9')
if ((disk_gb >= 30)); then pass "Free disk under ${HOME}: ${disk_gb} GB"; else warn "Free disk under ${HOME}: ${disk_gb} GB (30 GB or more recommended)"; fi

for tool in curl tar git jq sha256sum gh; do
  if command -v "$tool" >/dev/null 2>&1; then pass "${tool} installed"; else fail "${tool} missing (sudo apt-get install -y ${tool})"; fi
done

if command -v docker >/dev/null 2>&1; then
  if docker info >/dev/null 2>&1; then
    pass "Docker usable as $(id -un)"
  else
    warn "Docker installed but not usable as $(id -un): daemon stopped, or the user isn't in the docker group yet (log out and back in after usermod)"
  fi
else
  fail "Docker not installed (see docs/03-install-docker.md)"
fi

if [[ "$(id -u)" -eq 0 ]]; then
  fail "Running as root: the runner must run as a normal user"
else
  pass "Running as $(id -un), not root"
fi

if command -v systemctl >/dev/null 2>&1 && units=$(systemctl list-units --type=service --all --no-legend --plain 'actions.runner.*' 2>/dev/null); then
  if [[ -z "$units" ]]; then
    warn "No runner service installed yet"
  else
    while read -r unit _load _active sub _rest; do
      if [[ "$sub" == running ]]; then pass "Runner service ${unit} is running"; else warn "Runner service ${unit} is ${sub}"; fi
    done <<<"$units"
  fi
else
  warn "systemd not available: the runner can't be installed as a service here"
fi

# Any HTTP response means the connection works; only a failed connection fails.
code=$(curl -sS -o /dev/null --max-time 15 -w '%{http_code}' https://github.com 2>/dev/null) || code=000
if [[ "$code" != 000 ]]; then
  pass "github.com reachable over HTTPS"
else
  fail "github.com not reachable over HTTPS (the runner needs outbound HTTPS)"
fi

printf '\n%d failed, %d warnings\n' "$failures" "$warnings"
((failures == 0))
