# Ubuntu GitHub Actions runner

Everything needed to set up a **self-hosted GitHub Actions runner** on an Ubuntu machine, so
a private repository's CI runs on your own hardware instead of GitHub-hosted runners.

It's written to be followed by **[Claude Code](https://code.claude.com/docs) running on the
Ubuntu machine itself**: `CLAUDE.md` gives it the context and the ground rules, and
`docs/` has the step-by-step guides. A person can follow the same guides by hand.

## Quick start with Claude Code

On the Ubuntu machine (22.04 or 24.04 LTS), as a normal user:

```bash
git clone https://github.com/NovrusShehaj/ubuntu-actions-runner.git
cd ubuntu-actions-runner
claude
```

Then ask:

> Set up a self-hosted GitHub Actions runner on this machine for my repository
> `owner/repo`, following CLAUDE.md.

Claude Code checks the machine and asks you to confirm the repository, label and install
directory. Then it works through the guides. Two kinds of step it hands back to you to run
in your own terminal:

- **commands that need your sudo password**, which its shell can't type;
- **registration with GitHub** (`scripts/register-runner.sh`), so the registration token
  never passes through the chat.

## Doing it by hand

Follow [`docs/`](docs/README.md) in order:

1. [Overview](docs/01-overview.md): what you'll end up with, decisions, requirements
2. [Prepare Ubuntu](docs/02-prepare-ubuntu.md)
3. [Install Docker Engine](docs/03-install-docker.md)
4. [Install, register and start the runner](docs/04-install-and-register-runner.md)
5. [Point a repository's workflows at the runner](docs/05-connect-repository.md)

Then keep [Operations](docs/06-operations.md), [Security](docs/07-security.md) and
[Troubleshooting](docs/08-troubleshooting.md) to hand.

## What's here

| Path | Purpose |
| --- | --- |
| `CLAUDE.md` | Context and rules for Claude Code on the runner machine |
| `docs/` | Step-by-step guides, operations, security, troubleshooting |
| `scripts/check-host.sh` | Read-only health check: OS, resources, tools, Docker, runner services, network |
| `scripts/install-runner.sh` | Downloads the runner, verifies its SHA-256 checksum, unpacks it. No sudo, no registration |
| `scripts/register-runner.sh` | Registers a runner only after verifying a private repository. Run it yourself; `--dry-run` shows commands and `--replace` explicitly allows replacement |
| `tests/test_register_runner.py` | Offline registration regressions: fake GitHub CLI, configuration and service commands |

## Requirements in short

- Ubuntu **22.04 or 24.04 LTS**, x86_64 or arm64, with 2+ CPU cores, 8 GB of memory and
  30 GB or more of free disk recommended.
- Outbound HTTPS to GitHub and package registries. No inbound ports.
- A **private** repository you administer and an authenticated GitHub CLI (`gh`) that
  can read it. Personal accounts register runners per repository, so register one runner
  per repository; they can share the machine.

## Test the scripts

Run the offline registration suite with Python 3 and jq installed:

```bash
python3 -B -m unittest discover -s tests -v
```

The suite uses synthetic tokens and mocked GitHub and runner/service commands. CI runs the
same checks on GitHub-hosted Ubuntu runners; it does not register a runner or use credentials.

## Security in short

A self-hosted runner runs whatever its repository's workflows tell it to. Use it for
**private repositories only**, on a **dedicated machine or VM**, and remember that the
runner's user has Docker access, which is effectively root. Details in
[docs/07-security.md](docs/07-security.md).

This repository is public: keep machine-specific notes in `local/` (gitignored) and never
commit tokens, hostnames or private repository names.

## License

[MIT](LICENSE)
