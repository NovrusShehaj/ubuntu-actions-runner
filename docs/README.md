# Docs

Follow these in order the first time. Each guide ends with a check.

| Guide | What it covers |
| --- | --- |
| [01-overview.md](01-overview.md) | What you'll end up with, the decisions to make first, and requirements |
| [02-prepare-ubuntu.md](02-prepare-ubuntu.md) | Checking the machine, updates and basic packages |
| [03-install-docker.md](03-install-docker.md) | Docker Engine from Docker's own repository, and access for the runner's user |
| [04-install-and-register-runner.md](04-install-and-register-runner.md) | Downloading, registering and starting the runner as a service |
| [05-connect-repository.md](05-connect-repository.md) | Pointing a repository's workflows at the runner, and testing it |
| [06-operations.md](06-operations.md) | Status, logs, updates, disk cleanup, more runners, removal |
| [07-security.md](07-security.md) | What a self-hosted runner can do and how to keep it contained |
| [08-troubleshooting.md](08-troubleshooting.md) | Common failures and what to check |

If you're Claude Code, read [`../CLAUDE.md`](../CLAUDE.md) first: it sets the rules for
sudo, tokens and what may be committed to this public repository.
