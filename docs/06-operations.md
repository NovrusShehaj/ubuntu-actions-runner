# 6. Operations

Commands that run `./svc.sh` or `./config.sh` run from the runner's directory, such as
`~/actions-runner/repo`.

## Status and logs

```bash
scripts/check-host.sh                                  # overall health, read-only
systemctl list-units 'actions.runner.*'                # every runner service on this machine
sudo ./svc.sh status                                   # one runner
journalctl -u 'actions.runner.*' --since today         # service output
ls -t _diag/ | head                                    # the runner's own detailed logs
```

## Restart

```bash
sudo ./svc.sh stop && sudo ./svc.sh start
```

Restart after changing the runner user's groups, for example after adding it to `docker`.

## Updates

- **Runner:** it updates itself when GitHub releases a new version, unless it was
  registered with `--disableupdate` (the scripts here don't use it). Nothing to do.
- **Ubuntu:** security updates install automatically with `unattended-upgrades` (see
  [02-prepare-ubuntu.md](02-prepare-ubuntu.md)). Run `sudo apt-get upgrade` now and then for
  the rest, and reboot when `/var/run/reboot-required` exists.
- **Docker:** updates with apt, from Docker's repository.

## Disk space

Check what's using space:

```bash
df -h ~
docker system df
du -sh ~/actions-runner/*/_work 2>/dev/null
```

Clean up. These remove only things that can be re-downloaded, but **ask the owner before
running them**, and only when no job is running:

```bash
docker container prune -f --filter "until=24h"        # stopped containers older than a day
docker image prune -af --filter "until=168h"          # images unused for a week
docker builder prune -af --filter "until=168h"        # build cache
```

Old tool versions under `_work/_tool` can also be deleted while the runner is idle. Jobs
download what they need again.

To prune automatically, add a weekly cron job for the runner's user (`crontab -e`):

```cron
0 4 * * 0 docker system prune -af --filter "until=168h" >/dev/null 2>&1
```

That removes any image unused for a week, which is fine on a machine used only for CI.

## Add another runner

Repeat [04-install-and-register-runner.md](04-install-and-register-runner.md) with a new
directory, for another repository or for parallel jobs.

## Remove a runner

Run the last command in your own terminal, because it uses a removal token:

```bash
cd ~/actions-runner/repo
sudo ./svc.sh stop
sudo ./svc.sh uninstall
./config.sh remove --token "$(gh api -X POST repos/owner/repo/actions/runners/remove-token --jq .token)"
```

Without the GitHub CLI, copy a removal token from the runner's page on GitHub: **Settings →
Actions → Runners → (runner) → Remove**. After that, delete the directory, and the
repository's `CI_RUNS_ON` variable if nothing else uses the label.

If the machine is already gone, remove the runner from the same GitHub page. It shows as
Offline.
