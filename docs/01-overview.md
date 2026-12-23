# 1. Overview

## What you'll end up with

- One Ubuntu machine running the GitHub Actions runner as a **systemd service**, so it
  starts at boot and picks up jobs on its own.
- The runner registered for **one private repository** (or one runner per repository, if
  you have several; see below), with a **custom label** such as `myapp-ubuntu`.
- **Docker Engine**, so jobs can start containers (for example a test database).
- The repository's workflows choosing that runner through the label, ideally via a
  repository variable, so you can switch between GitHub-hosted and self-hosted without
  editing workflow files (see [05-connect-repository.md](05-connect-repository.md)).

Jobs then run on this machine instead of on GitHub's runners, and don't use your account's
included GitHub-hosted compute.

## Decide first

1. **Which repositories.** Personal GitHub accounts can only register runners per
   repository: there are no account-wide runners. For several repositories, register one
   runner per repository, each in its own directory with its own service. They can all
   live on this one machine. (Organizations can share runners across repositories with
   organization-level runners, if you move the repositories into one.)
2. **Label.** A short name the workflows will ask for, like `<repo>-ubuntu`. Every
   self-hosted runner also gets the automatic labels `self-hosted`, `linux` and `x64` (or
   `arm64`), but a custom label is safest because it matches only this runner.
3. **User.** The runner runs as a normal (non-root) user. On a machine used only for CI,
   your own login user is fine. Docker access makes that user root-equivalent anyway (see
   [07-security.md](07-security.md)).
4. **Install directory.** One directory per runner, for example `~/actions-runner/<repo>`.

## Requirements

| | Minimum | Recommended |
| --- | --- | --- |
| OS | Ubuntu 22.04 LTS | **Ubuntu 24.04 LTS** |
| Architecture | x86_64 or arm64 | x86_64 |
| CPU | 2 cores | 4 cores |
| Memory | 4 GB | 8 GB or more |
| Free disk | 30 GB | 50 GB or more (Docker images, caches, tool versions) |
| Network | Outbound HTTPS to GitHub and package registries | No inbound ports needed |

**Why an LTS release matters:** workflows that use `actions/setup-python` download prebuilt
Python versions made for the Ubuntu releases GitHub's own runners use (22.04 and 24.04).
On other releases or distributions that step can fail. `actions/setup-node` is less
fussy, but sticking to LTS keeps the machine as close to GitHub's runners as possible.

## How a job reaches this machine

The runner keeps an outbound HTTPS connection to GitHub and polls for work. When a
workflow job asks for a label this runner has, GitHub hands the job to it. The runner
checks out the code into its work directory (`_work/`), runs the steps as the runner's
user, then waits for the next job. **One runner runs one job at a time.** Several jobs
queue up, or you can add more runner instances (see [06-operations.md](06-operations.md)).

## Cost

Self-hosted runners don't use your account's included GitHub-hosted minutes. GitHub
announced a small per-minute platform charge for self-hosted runners on private
repositories, starting March 2026, then said it was postponing it. Check GitHub's current
Actions billing docs. If your account is over its Actions spending limit, test one
job after setup: it's not documented whether GitHub still hands jobs to self-hosted
runners in that state.
