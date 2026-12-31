# 8. Troubleshooting

Start with `scripts/check-host.sh` and `journalctl -u 'actions.runner.*' --since "1 hour ago"`.

## Runner shows as Offline on GitHub

- Is the service running? `systemctl list-units 'actions.runner.*'`. If not, `sudo ./svc.sh
  start` in its directory and read `journalctl` for the error.
- Can the machine reach GitHub? `scripts/check-host.sh` checks HTTPS to github.com.
- Is the clock synchronized? `timedatectl status`. A drifting clock breaks the runner's
  authentication.
- Look at the newest `_diag/Runner_*.log` in the runner's directory.

## Job waits for a runner forever

The job says "Waiting for a runner to pick up this job":

- **Label mismatch.** Compare the job's `runs-on` (or the `CI_RUNS_ON` variable) with the
  runner's labels under **Settings → Actions → Runners**. They must match exactly.
- **Wrong repository.** A runner registered for one repository never takes jobs from
  another. Register one per repository.
- **Busy.** One runner runs one job at a time; later jobs queue. Add a runner for
  parallel jobs.
- **Offline.** See above.
- **Account billing.** If the account is over its Actions spending limit, GitHub may not
  hand out jobs at all. Check **Settings → Billing and plans**.

## `permission denied ... /var/run/docker.sock`

The runner's user can't use Docker. Add it to the group, then restart the service so it
picks up the new group:

```bash
sudo usermod -aG docker "$USER"
cd ~/actions-runner/repo && sudo ./svc.sh stop && sudo ./svc.sh start
```

## `actions/setup-python`: version not found

`setup-python` only has prebuilt Python for the Ubuntu releases GitHub's runners use
(22.04 and 24.04 LTS). Run `scripts/check-host.sh` to check the release. Either move to an
LTS release, or change the workflow to install Python another way (for example with
`astral-sh/setup-uv` and `uv python install`).

## `config.sh` fails during registration

- `NotFound` or `404`: the URL must be `https://github.com/owner/repo` for a repository the
  token was created for, and the token must be under an hour old. Get a new one.
- "Registration refused": verify that `gh` is installed and authenticated on
  `github.com`, that it can read the exact repository, and that the repository's
  visibility is private. Public, internal, unknown, or mismatched repositories are
  intentionally rejected. Do not bypass this by supplying a manual token.
- "A runner exists with the same name": replacement is disabled by default. Set a
  different `RUNNER_NAME`. Use `--replace` only if you intentionally want to replace
  the existing registration after checking which runner uses that name. A locally
  configured directory is refused regardless of this flag; use a fresh directory or
  follow the intentional removal procedure.
- "Must not run with sudo": run the script as the normal user. It calls sudo itself where
  needed.

## `install-runner.sh`: no checksum found, or API rate limit

The script reads the latest version and its checksum from GitHub's API, which allows 60
unauthenticated requests an hour. Copy both from **Settings → Actions → Runners → New
self-hosted runner** and pass them in:

```bash
RUNNER_VERSION=2.x.y RUNNER_SHA256=<hash> scripts/install-runner.sh ~/actions-runner/repo
```

## `sudo: a terminal is required to read the password`

Claude Code's shell can't type a sudo password. Run that command yourself, in your own
terminal.

## Disk full

See [06-operations.md](06-operations.md#disk-space).
