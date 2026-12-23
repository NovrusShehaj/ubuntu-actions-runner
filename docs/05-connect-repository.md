# 5. Point a repository's workflows at the runner

A workflow job runs on this machine when its `runs-on` asks for a label the runner has.

## Recommended: a repository variable

Write each job's `runs-on` like this:

```yaml
jobs:
  build:
    runs-on: ${{ vars.CI_RUNS_ON || 'ubuntu-latest' }}
```

With no variable set, the job uses GitHub's hosted Ubuntu runner. Set the variable to the
runner's label to move the job onto this machine:

```bash
gh variable set CI_RUNS_ON --body repo-ubuntu --repo owner/repo
```

Or use the web UI: **Settings → Secrets and variables → Actions → Variables → New repository
variable**. To move back to GitHub-hosted runners, delete it:

```bash
gh variable delete CI_RUNS_ON --repo owner/repo
```

This switches every job that uses the expression, with no workflow edit either way.

## Alternative: name the label directly

```yaml
    runs-on: [self-hosted, repo-ubuntu]
```

That's simpler, but switching back means editing the workflow.

## What the jobs can expect on this machine

- **Tools:** `actions/setup-python` and `actions/setup-node` download the versions a
  workflow asks for into the runner's tool cache (`_work/_tool`) on first use, then reuse
  them.
- **Docker** is available to every job, as the runner's user.
- **The work directory persists between jobs.** `actions/checkout` cleans the repository
  checkout, but files a job writes elsewhere stay on the machine.
- **One job at a time per runner.** A workflow with three jobs runs them one after another
  unless you register more runners (see [04-install-and-register-runner.md](04-install-and-register-runner.md#several-repositories-or-parallel-jobs)).

## Test it

1. Start a run: push a commit, re-run the latest run from the **Actions** tab, or use
   `gh workflow run <workflow-file> --ref <branch> --repo owner/repo` if the workflow has a
   `workflow_dispatch` trigger.
2. Watch the machine pick it up:

   ```bash
   journalctl -u 'actions.runner.*' -f
   ```

   You'll see `Running job: <job name>`, then the result.
3. In the job's log on GitHub, the *Set up job* step shows the **Runner name**, which should
   be this runner's.

If the job sits at "Waiting for a runner to pick up this job", see
[08-troubleshooting.md](08-troubleshooting.md#job-waits-for-a-runner-forever).
