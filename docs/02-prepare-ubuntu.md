# 2. Prepare Ubuntu

## Check the machine

```bash
scripts/check-host.sh
```

It's read-only. At this stage, expect warnings or failures only for Docker (installed in
the next guide) and the runner service (installed in guide 4). Fix anything else first:

- **OS isn't 22.04 or 24.04 LTS:** see [01-overview.md](01-overview.md#requirements).
- **Running as root:** log in as a normal user. The runner refuses to run as root.
- **Low memory or disk:** builds and container images need room. Free space or resize the
  machine.

## Update the system and install the basics

```bash
sudo apt-get update
sudo apt-get upgrade -y
sudo apt-get install -y curl git jq tar ca-certificates gh
```

The GitHub CLI is required to verify repository privacy before registration. If `gh` is
unavailable in your package sources, use the
[official installation instructions](https://cli.github.com/).

## Keep security updates on

Ubuntu installs `unattended-upgrades` by default. Check it's enabled:

```bash
systemctl is-enabled unattended-upgrades
```

If it isn't: `sudo apt-get install -y unattended-upgrades && sudo dpkg-reconfigure -plow unattended-upgrades`.

## Keep the clock right

Runner authentication fails if the clock drifts.

```bash
timedatectl status | grep -E "synchronized|NTP service"
```

You want `System clock synchronized: yes`. If NTP is inactive: `sudo timedatectl set-ntp true`.

## Stop the machine sleeping

A laptop or desktop that suspends will drop jobs. On a desktop install:

```bash
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

## Check

```bash
scripts/check-host.sh
```

Everything except Docker and the runner service should pass.
