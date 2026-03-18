#!/usr/bin/env bash
set -euo pipefail

# Ubuntu/Debian bootstrap script for this project.
# Installs system dependencies: docker, docker compose plugin, git, nodejs, npm, pm2.

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root, e.g.: sudo bash scripts/setup-linux.sh"
  exit 1
fi

if [[ ! -f /etc/os-release ]]; then
  echo "Cannot detect operating system. /etc/os-release is missing."
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release
DISTRO_ID="${ID:-}"
DISTRO_LIKE="${ID_LIKE:-}"

if [[ "${DISTRO_ID}" != "ubuntu" && "${DISTRO_ID}" != "debian" && "${DISTRO_LIKE}" != *"debian"* ]]; then
  echo "This script supports Ubuntu/Debian family only."
  echo "Detected: ID=${DISTRO_ID}, ID_LIKE=${DISTRO_LIKE}"
  exit 1
fi

PROJECT_USER="${SUDO_USER:-${USER:-root}}"
if [[ -z "${PROJECT_USER}" || "${PROJECT_USER}" == "root" ]]; then
  echo "Warning: Could not detect a non-root user. Docker group assignment will be skipped."
fi

echo "[1/7] Updating apt package index..."
apt-get update -y

echo "[2/7] Installing base packages..."
apt-get install -y \
  ca-certificates \
  curl \
  gnupg \
  lsb-release \
  apt-transport-https \
  software-properties-common \
  git \
  jq \
  python3 \
  python3-pip \
  build-essential

echo "[3/7] Installing Docker Engine + Compose plugin..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/${DISTRO_ID}/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

ARCH="$(dpkg --print-architecture)"
CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME}")"

echo \
  "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${DISTRO_ID} ${CODENAME} stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

systemctl enable docker
systemctl start docker

if id "${PROJECT_USER}" >/dev/null 2>&1 && [[ "${PROJECT_USER}" != "root" ]]; then
  echo "[4/7] Adding ${PROJECT_USER} to docker group..."
  usermod -aG docker "${PROJECT_USER}" || true
fi

echo "[5/7] Installing Node.js 20 + npm..."
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs

echo "[6/7] Installing PM2 globally..."
npm install -g pm2

echo "[7/7] Verifying installed versions..."
set +e

echo "\n=== Versions ==="
if command -v docker >/dev/null 2>&1; then
  docker --version
fi
if command -v docker >/dev/null 2>&1; then
  docker compose version
fi
if command -v node >/dev/null 2>&1; then
  node --version
fi
if command -v npm >/dev/null 2>&1; then
  npm --version
fi
if command -v pm2 >/dev/null 2>&1; then
  pm2 --version
fi
if command -v python3 >/dev/null 2>&1; then
  python3 --version
fi
if command -v git >/dev/null 2>&1; then
  git --version
fi

set -e

echo "\nSetup complete."
if [[ "${PROJECT_USER}" != "root" ]]; then
  echo "Important: log out and log in again (or reboot) so docker group changes apply for user: ${PROJECT_USER}."
fi
