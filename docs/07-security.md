# 7. Security

A self-hosted runner runs **whatever the workflows of its repository tell it to**, as the
runner's user, on this machine. Set it up with that in mind.

## Rules

1. **Private repositories only.** Never register this runner for a public repository.
   Anyone can open a pull request from a fork, and workflows triggered by it could run
   their code here. On a private repository, only people with access to the repository
   can trigger runs. The registration script fails closed unless an authenticated GitHub
   CLI verifies both private visibility and repository identity. It rechecks before
   configuration and requires explicit `--replace` to replace a same-name runner.
   This check is not continuous: remove the runner before changing a repository's
   visibility, including changing it to internal.
2. **Use a dedicated machine or VM.** Don't keep personal files, SSH keys, browser sessions,
   password managers or cloud credentials on it. Any job can read whatever the runner's
   user can read.
3. **Docker access is root access.** Members of the `docker` group can start a container
   that mounts the host's filesystem. Treat the runner's user as root-equivalent, which
   is another reason for a dedicated machine.
4. **Never run the runner as root.** The scripts refuse to.
5. **Keep it updated.** Ubuntu security updates (`unattended-upgrades`) and Docker by apt;
   the runner updates itself.
6. **No inbound ports.** The runner only connects out to GitHub over HTTPS. If you use a
   firewall, deny inbound by default (`sudo ufw default deny incoming`, with `sudo ufw
   allow OpenSSH` first if you manage the machine over SSH).

## Tokens and credentials

- **Registration and removal tokens** are short-lived (about an hour) and can only add or
  remove a runner. Still, never paste them into a chat, commit them, or save them in a
  file. After verifying repository privacy, `scripts/register-runner.sh` gets the
  token from the GitHub CLI or a hidden prompt, and passes it straight to `config.sh`. While `config.sh` runs, the token is
  visible to other users of the machine in the process list, which is one more reason the
  machine should have no other users.
- **The runner's own credentials** live in its directory (`.runner`, `.credentials`,
  `.credentials_rsaparams`). Keep `~/actions-runner` readable only by the runner's user
  (`chmod 700 ~/actions-runner`). Anyone who copies those files can impersonate the
  runner.
- **Actions secrets** reach this machine as environment variables while a job that uses
  them runs.

## The machine isn't wiped between jobs

The work directory, the tool cache, Docker images and anything a job writes outside the
checkout stay on the machine. `actions/checkout` cleans the repository checkout itself.
For your own private repositories that's normally fine. If you need a clean machine for
every job, look at ephemeral runners (`config.sh --ephemeral`, re-registered after each
job), which this setup doesn't cover.

## This repository is public

Never commit hostnames, IP addresses, private repository names, usernames, tokens or logs
to it. Keep machine-specific notes in `local/`, which is gitignored.
