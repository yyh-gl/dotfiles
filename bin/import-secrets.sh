#!/bin/zsh
# make nix-apply-hobby の最後に（sudoを外して）呼ばれる。1Password CLIのdesktop app統合（biometric認可）は
# 単一のターミナルセッションにスコープされる仕様で、sudo経由（sudo -uでの同一ユーザーへの切り替えも含む）だと
# 新しいセッションとして扱われ「no active session found」で失敗する。そのためop呼び出しはhome-manager
# activation（sudo darwin-rebuild switch配下）から外し、ここでユーザーセッションのまま直接実行する。
# 詳細はAGENTS.mdの「1Password Secrets Management」を参照。
set -u

umask 077

DOTFILES_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OP="/etc/profiles/per-user/$(whoami)/bin/op"

if [[ ! -x "$OP" ]]; then
  echo "error: $OP が見つかりません。先に make nix-apply-hobby を実行してください" >&2
  exit 1
fi

fail_count=0

op_read() { # <op:// reference> <output file>
  if "$OP" read "$1" --out-file "$2" --force; then
    chmod 600 "$2"
  else
    echo "warning: op read failed for $1, skipping $2" >&2
    fail_count=$((fail_count + 1))
  fi
}

op_inject() { # <template> <output file>
  if "$OP" inject -i "$1" -o "$2" --force; then
    chmod 600 "$2"
  else
    echo "warning: op inject failed for $1, skipping $2" >&2
    fail_count=$((fail_count + 1))
  fi
}

mkdir -p "$HOME/.ssh/keys"
chmod 700 "$HOME/.ssh" "$HOME/.ssh/keys"
op_read "op://PC/GitHub/private_key?ssh-format=openssh" "$HOME/.ssh/keys/github_yyh-gl"

mkdir -p "$HOME/.config/git"
op_read "op://PC/GitHub Signing/private_key?ssh-format=openssh" "$HOME/.config/git/github_signing_ed25519"
if public_key="$("$OP" read "op://PC/GitHub Signing/public_key")"; then
  printf '%s %s\n' "yhonda.95.gl@gmail.com" "$public_key" > "$HOME/.config/git/allowed_signers"
else
  echo "warning: op read failed for the signing public key, skipping allowed_signers" >&2
  fail_count=$((fail_count + 1))
fi

for pair in \
  "ssh-config.tpl:.ssh/config" \
  "aws-credentials.tpl:.aws/credentials" \
  "kube-config.tpl:.kube/config" \
  "deck-credentials.tpl:.local/share/deck/credentials.json"
do
  tpl="${pair%%:*}"
  out="${pair##*:}"
  mkdir -p "$(dirname "$HOME/$out")"
  op_inject "$DOTFILES_DIR/op-templates/$tpl" "$HOME/$out"
done

if (( fail_count > 0 )); then
  echo "warning: $fail_count 件のシークレット取得に失敗しました" >&2
  exit 1
fi
