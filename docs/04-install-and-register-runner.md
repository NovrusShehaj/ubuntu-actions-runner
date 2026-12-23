# 4. Install, register and start the runner

Repeat this guide once per repository. Each repository's runner gets its own directory
and its own service.

In the examples, `owner/repo` is the repository and `repo-ubuntu` is its label.
Substitute your own values.

## 1. Download and verify the runner

As the user the runner will run as (not root):

```bash
mkdir -p ~/actions-runner
chmod 700 ~/actions-runner
scripts/install-runner.sh ~/actions-runner/repo
```

The script:

1. finds the latest runner release, or uses `RUNNER_VERSION`;
2. reads that release's SHA-256 checksum from its release notes, or uses `RUNNER_SHA256`;
3. downloads the package and unpacks it **only if the checksum matches**.

It never registers anything. If it can't find the checksum, or GitHub's API rate limit
blocks it, open the repository's **Settings → Actions → Runners → New self-hosted runner**
page. Pick Linux and your architecture, then copy the version and the hash from the
`shasum` line:

```bash
RUNNER_VERSION=2.x.y RUNNER_SHA256=<hash> scripts/install-runner.sh ~/actions-runner/repo
```

## 2. Install the runner's system dependencies

```bash
sudo ~/actions-runner/repo/bin/installdependencies.sh
```

This installs the libraries the runner needs (ICU and others). It's safe to run again.

## 3. Register and start the service: run this in your own terminal

This step handles a registration token and may ask for your sudo password, so **run it
yourself** rather than through an assistant:

```bash
scripts/register-runner.sh ~/actions-runner/repo owner/repo repo-ubuntu
```

Where the token comes from:

- **The GitHub CLI, if it's logged in** (`gh auth status`) with admin rights on the
  repository. The script asks GitHub for a short-lived registration token directly, and
  you never see it.
- **Otherwise, a hidden prompt.** Copy the token from **Settings → Actions → Runners → New
  self-hosted runner** (the `--token` value in the *Configure* section). It expires after
  one hour.

Then the script:

1. registers the runner with the name `<hostname>-repo` (override with `RUNNER_NAME`) and
   your label, replacing any old runner with the same name;
2. installs it as a systemd service running as you;
3. starts the service.

To see the exact commands first, add `--dry-run`. That doesn't need a token.

## Check

```bash
systemctl list-units 'actions.runner.*'
scripts/check-host.sh
```

- The service `actions.runner.<owner>-<repo>.<runner-name>.service` is `active (running)`.
- On GitHub, **Settings → Actions → Runners** lists the runner as **Idle**, with the labels
  `self-hosted`, `Linux`, `X64` and yours.
- `check-host.sh` reports no failures and no warnings.

## Several repositories, or parallel jobs

- **Another repository:** repeat this guide with a new directory, such as
  `~/actions-runner/other-repo`, and that repository's name and label.
- **Parallel jobs for one repository:** one runner runs one job at a time. Register a
  second runner for the same repository in another directory, such as
  `~/actions-runner/repo-2`, with the **same label** and a different `RUNNER_NAME`.
  Jobs then spread across both.
