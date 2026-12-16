#!/usr/bin/env bash
# Idempotent build-time install for Wade-O-Lution Cloud Agent environments.
# Based on Wade-O-Lution-Inc/integrity-ts .cursor/cloud-agent/install.sh.
# Pinned tool versions, idempotent stamp checks, no credentials.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPOS_ROOT="${REPOS_ROOT:-$(cd "$REPO_ROOT/.." && pwd)}"

NODE_MAJOR="22"
UV_VERSION="0.12.21"
PRE_COMMIT_VERSION="4.6.2"
GITLEAKS_VERSION="8.24.2"
KUBECTL_VERSION="1.35.9"
HELM_VERSION="3.22.0"
K3D_VERSION="5.9.0"
AWSCLI_VERSION="2.37.7"
GH_STACK_VERSION="0.1.1"
PG_MAJOR="16"
PG_CLUSTER="dataapi"
PG_PORT="55432"

BIN_DIR="$HOME/.local/bin"
mkdir -p "$BIN_DIR"
export PATH="$BIN_DIR:$PATH"

log() { printf '\n==> %s\n' "$*"; }
has_repo() { [ -d "$REPOS_ROOT/$1" ]; }

apt_install() {
  local missing=()
  for pkg in "$@"; do
    dpkg -s "$pkg" 2>/dev/null | grep -q '^Status: install ok installed' || missing+=("$pkg")
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    sudo apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      -o Dpkg::Options::=--force-confold "${missing[@]}"
  fi
}

lock_unchanged() {
  local stamp="$1"; shift
  [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$(cat "$@" | sha256sum | cut -d' ' -f1)" ]
}

write_stamp() {
  local stamp="$1"; shift
  cat "$@" | sha256sum | cut -d' ' -f1 >"$stamp"
}

git_exclude() {
  local exclude_file
  exclude_file="$(git rev-parse --git-path info/exclude)"
  mkdir -p "$(dirname "$exclude_file")"
  grep -qxF "$1" "$exclude_file" 2>/dev/null || echo "$1" >>"$exclude_file"
}

install_binary() {
  local name="$1" version_cmd="$2" expect="$3" url="$4" member="${5:-}"
  if $version_cmd 2>/dev/null | grep -qF "$expect"; then
    return
  fi
  local tmp
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/download" "$url"
  case "$url" in
    *.zip) unzip -o -q "$tmp/download" "$member" -d "$tmp" && install -m 0755 "$tmp/$member" "$BIN_DIR/$name" ;;
    *.tar.gz) tar -xzf "$tmp/download" -C "$tmp" "$member" && install -m 0755 "$tmp/$member" "$BIN_DIR/$name" ;;
    *) install -m 0755 "$tmp/download" "$BIN_DIR/$name" ;;
  esac
  rm -rf "$tmp"
}

log "System packages"
apt_install curl unzip jq ca-certificates git docker.io

log "uv $UV_VERSION + Python 3.12"
if ! uv --version 2>/dev/null | grep -q "^uv $UV_VERSION"; then
  curl -LsSf "https://astral.sh/uv/$UV_VERSION/install.sh" | env UV_INSTALL_DIR="$BIN_DIR" INSTALLER_NO_MODIFY_PATH=1 sh
fi
uv python install 3.12

log "pre-commit $PRE_COMMIT_VERSION"
uv tool install --quiet "pre-commit==$PRE_COMMIT_VERSION"

log "gitleaks $GITLEAKS_VERSION"
install_binary gitleaks "gitleaks version" "$GITLEAKS_VERSION" \
  "https://github.com/gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" gitleaks

log "kubectl $KUBECTL_VERSION, helm $HELM_VERSION, k3d $K3D_VERSION"
install_binary kubectl "kubectl version --client" "v$KUBECTL_VERSION" \
  "https://dl.k8s.io/release/v$KUBECTL_VERSION/bin/linux/amd64/kubectl"
install_binary helm "helm version --short" "v$HELM_VERSION" \
  "https://get.helm.sh/helm-v$HELM_VERSION-linux-amd64.tar.gz" linux-amd64/helm
install_binary k3d "k3d version" "v$K3D_VERSION" \
  "https://github.com/k3d-io/k3d/releases/download/v$K3D_VERSION/k3d-linux-amd64"

log "AWS CLI $AWSCLI_VERSION"
if ! aws --version 2>/dev/null | grep -q "aws-cli/$AWSCLI_VERSION "; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/awscli.zip" "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-$AWSCLI_VERSION.zip"
  unzip -q "$tmp/awscli.zip" -d "$tmp"
  "$tmp/aws/install" --install-dir "$HOME/.local/aws-cli" --bin-dir "$BIN_DIR" --update
  rm -rf "$tmp"
fi

log "gh-stack $GH_STACK_VERSION (best effort: needs an authenticated gh)"
if command -v gh >/dev/null 2>&1; then
  if ! gh extension list 2>/dev/null | grep -q "gh-stack.*v$GH_STACK_VERSION"; then
    gh extension remove gh-stack >/dev/null 2>&1 || true
    gh extension install github/gh-stack --pin "v$GH_STACK_VERSION" || echo "WARN: gh-stack not installed (gh not authenticated?)"
  fi
else
  echo "WARN: gh not found; skipping gh-stack"
fi

if [ -f "$REPO_ROOT/package-lock.json" ]; then
  log "Node $NODE_MAJOR + npm ci"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [ -s "$NVM_DIR/nvm.sh" ]; then
    set +u
    # shellcheck disable=SC1091
    . "$NVM_DIR/nvm.sh"
    nvm install "$NODE_MAJOR" >/dev/null
    nvm alias default "$NODE_MAJOR" >/dev/null
    export PATH="$(dirname "$(nvm which "$NODE_MAJOR")"):$PATH"
    set -u
  fi
  cd "$REPO_ROOT"
  stamp="node_modules/.cursor-install-stamp"
  if lock_unchanged "$stamp" package-lock.json; then
    echo "node_modules matches package-lock.json; skipping npm ci"
  else
    npm ci --no-fund
    write_stamp "$stamp" package-lock.json
  fi
fi

if [ -f "$REPO_ROOT/requirements.lock" ] && [ -f "$REPO_ROOT/requirements-dev.txt" ]; then
  log "Python 3.12 venv (requirements.lock + requirements-dev.txt)"
  cd "$REPO_ROOT"
  git_exclude ".venv/"
  [ -x .venv/bin/python ] || uv venv --python 3.12 .venv
  stamp=".venv/.cursor-install-stamp"
  if lock_unchanged "$stamp" requirements.lock requirements-dev.txt requirements.txt; then
    echo ".venv matches lockfiles; skipping"
  else
    uv pip install --python .venv/bin/python -r requirements.lock -r requirements-dev.txt
    write_stamp "$stamp" requirements.lock requirements-dev.txt requirements.txt
  fi
fi

if has_repo infra-terraform && [ -f "$REPOS_ROOT/infra-terraform/.terraform-version" ]; then
  cd "$REPOS_ROOT/infra-terraform"
  tf_version="$(tr -d '[:space:]' <.terraform-version)"
  tg_version="$(tr -d '[:space:]' <.terragrunt-version)"
  log "terraform $tf_version, terragrunt $tg_version"
  install_binary terraform "terraform version" "Terraform v$tf_version" \
    "https://releases.hashicorp.com/terraform/$tf_version/terraform_${tf_version}_linux_amd64.zip" terraform
  install_binary terragrunt "terragrunt --version" "v$tg_version" \
    "https://github.com/gruntwork-io/terragrunt/releases/download/v$tg_version/terragrunt_linux_amd64"
fi

log "Tool versions"
for cmd in "node --version" "npm --version" "uv --version" "python3.12 --version" "pre-commit --version" \
  "gitleaks version" "kubectl version --client" "helm version --short" "k3d version" "docker --version" \
  "aws --version" "gh --version" "jq --version"; do
  printf '%-28s %s\n' "${cmd%% *}" "$($cmd 2>/dev/null | head -1 || echo missing)"
done

log "Cloud Agent install complete"
