#!/usr/bin/env bash
# Runs once when the sandbox is created. Pinned versions, so every sandbox is the same.
set -euo pipefail

sudo chown "$(id -u):$(id -g)" .pixi   # the volume mount starts out owned by root
curl -fsSL https://pixi.sh/install.sh | PIXI_VERSION=v0.85.0 PIXI_NO_PATH_UPDATE=1 bash
curl -fsSL https://get.pulumi.com | sh -s -- --version 3.260.0 --no-edit-path
"$HOME/.pixi/bin/pixi" install

# Secret scanner + pre-commit hook, so nothing secret gets committed from the sandbox either.
arch=$(uname -m | sed 's/aarch64/arm64/; s/x86_64/x64/')
curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v8.28.0/gitleaks_8.28.0_linux_${arch}.tar.gz" \
  | sudo tar -xz -C /usr/local/bin gitleaks
git config core.hooksPath .githooks

# Throwaway SSH key for the demo VM. It lives and dies with this sandbox; laptop keys never enter.
mkdir -p ~/.ssh
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N "" -C "iac-agents-demo-sandbox" -f ~/.ssh/id_ed25519
