# 3. Install Docker Engine

Jobs that start containers (service containers, `docker run` in a test script, container
actions) need Docker Engine on the runner machine. Install it from **Docker's own apt
repository**, not Ubuntu's `docker.io` package or a Snap: Docker's packages are the
current releases and include the Compose and Buildx plugins.

These are Docker's documented steps for Ubuntu. If any of them fails, check the current
version at https://docs.docker.com/engine/install/ubuntu/, which changes from time to time.

## Remove conflicting packages

```bash
for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
  sudo apt-get remove -y "$pkg"
done
```

"Not installed" messages are fine.

## Add Docker's repository

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" |
  sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
sudo apt-get update
```

## Install

```bash
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
```

## Give the runner's user access

The runner runs jobs as a normal user, and that user needs to reach the Docker daemon:

```bash
sudo usermod -aG docker "$USER"
```

Group changes apply to **new** logins. Log out and back in, or reboot, before testing. If a
runner service is already installed, restart it afterwards (`sudo ./svc.sh stop && sudo
./svc.sh start` in the runner's directory) so it picks up the group.

Membership of the `docker` group is effectively root access to the machine. That's
expected for a CI machine; see [07-security.md](07-security.md).

## Optional: cap container log sizes

Docker keeps container logs forever by default. On a CI machine that runs many containers,
cap them:

```bash
sudo tee /etc/docker/daemon.json >/dev/null <<'EOF'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
EOF
sudo systemctl restart docker
```

If `/etc/docker/daemon.json` already exists, merge these keys instead of overwriting it.

## Check

In a new login session:

```bash
docker run --rm hello-world
scripts/check-host.sh
```

`hello-world` should print its greeting, and `check-host.sh` should now pass the Docker
check. Only the runner service warning should remain.
