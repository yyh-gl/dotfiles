#!/bin/bash
set -euo pipefail

# インストール直後のシェルにはNixのPATHが通っていないため、フルパスでも確認する
NIX="$(command -v nix || echo /nix/var/nix/profiles/default/bin/nix)"
if [ -x "$NIX" ]; then
  echo "Nix is already installed: $("$NIX" --version)"
  exit 0
fi

echo "Installing Nix (official multi-user)..."
# `sh <(curl ...)`だとダウンロードに失敗しても空のスクリプトが成功扱いになるため、先にファイルへ保存する
installer="$(mktemp)"
trap 'rm -f "$installer"' EXIT
curl --proto '=https' --tlsv1.2 -fsSL -o "$installer" https://nixos.org/nix/install
sh "$installer" --daemon

mkdir -p ~/.config/nix
if ! grep -q 'experimental-features' ~/.config/nix/nix.conf 2>/dev/null; then
  echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
fi

echo "Nix installed. Continue with the first nix-darwin switch (make init-hobby / init-work does this); use make nix-apply-* only after that."
