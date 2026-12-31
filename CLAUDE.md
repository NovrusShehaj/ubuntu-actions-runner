# Instructions for Claude Code

This repository sets up a **GitHub Actions self-hosted runner on Ubuntu**. You're
running on the machine that will host the runner. Your job is to help its owner set the
runner up, check it, and keep it running, by following the guides in `docs/` in order.

## Start here

1. Read `docs/README.md`, then `docs/01-overview.md`.
2. Before changing anything, run `scripts/check-host.sh` (read-only) and tell the owner
   what passed, warned and failed.
3. Confirm these values with the owner and note them in `local/setup-notes.md`
   (gitignored; create the folder if it's missing):
   - the repository or repositories the runner is for, as `owner/name`;
   - the runner label each repository's workflows will use (default: `<repo>-ubuntu`);
   - the install directory for each runner (default: `~/actions-runner/<repo>`).
4. Work through `docs/02-prepare-ubuntu.md` to `docs/05-connect-repository.md` one step at
   a time. After each step, run its check and say what you saw before moving on.

## Rules

- **This repository is public.** Never commit hostnames, IP addresses, private repository
  names, usernames, tokens or logs. Keep anything machine-specific in `local/`, which is
  gitignored. Commit only general improvements to the docs or scripts, and only when the
  owner asks.
- **Registration and removal tokens never pass through you.** Don't ask the owner to
  paste a token into the chat, don't echo one, and don't write one to a file.
  `scripts/register-runner.sh` first verifies repository privacy through the authenticated
  GitHub CLI, then gets the token from the CLI or prompts for it with hidden input, so the
  owner runs that script **in their own terminal**. Give them the
  exact command and wait for them to report back.
- **sudo:** run `sudo -n true` first. If it fails, sudo needs a password that your shell
  can't type: give the owner the exact command to run in their own terminal and wait.
  Never configure passwordless sudo, and never edit `/etc/sudoers`.
- **The runner never runs as root.** Install and register it as a normal user (the scripts
  refuse to run as root).
- **Check before changing.** Look at the current state (installed packages, existing
  runner directories, `systemctl list-units 'actions.runner.*'`) before installing or
  removing anything. Ask before deleting a runner directory, removing a runner from
  GitHub, or pruning Docker data.
- **Prefer the official sources when a command fails.** Docker's install steps and the
  runner's release format change over time: check https://docs.docker.com/engine/install/ubuntu/
  and the runner's releases page rather than guessing.
- **Private repositories only.** Never register this runner for a public repository. A
  pull request from a fork could run code on this machine. The script refuses any target
  it cannot verify as private. Never bypass this check or add `--replace` without the
  owner's explicit approval. See `docs/07-security.md`.

## Files

- `docs/`: the step-by-step guides, plus operations, security and troubleshooting.
- `scripts/check-host.sh`: read-only health check. Safe to run at any time.
- `scripts/install-runner.sh <dir>`: downloads the runner, verifies its SHA-256 and
  unpacks it. No sudo, no registration.
- `scripts/register-runner.sh <dir> <owner/repo> <label>`: registers the runner and
  installs its systemd service. **The owner runs this one**; `--dry-run` verifies the
  private repository and shows the commands without registration or service changes,
  and you may run that.
