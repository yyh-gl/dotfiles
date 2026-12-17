#!/bin/zsh
# KiriToru（自作のmacOS用スクリーンショットアプリ、https://github.com/yyh-gl/KiriToru）をソースから
# ビルドしてインストールする。SwiftPM/swiftc/codesignがmacOSネイティブに依存しNixでのビルドが難しいため、
# git clone + scripts/build.shをそのまま呼ぶ独立スクリプトにしている。home-manager activationの内側に
# 置かないのは、コード署名がログインキーチェーンを読むため（1Password opコマンドと同じ理由でsudo配下の
# activationでは失敗しうる。AGENTS.mdの「1Password Secrets Management」を参照）。
# make nix-apply-hobby/nix-apply-workの最後に（sudoを外して）呼ばれる。
set -eu

PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

REPO_URL="https://github.com/yyh-gl/KiriToru.git"
SRC_DIR="$HOME/.local/share/kiritoru/src"
STAMP="$HOME/.local/share/kiritoru/.built-commit"
APP_DEST="/Applications/KiriToru.app"
SIGN_IDENTITY_NAME="KiriToru"

mkdir -p "$(dirname "$SRC_DIR")"

if [[ -d "$SRC_DIR/.git" ]]; then
  if git -C "$SRC_DIR" fetch --quiet origin main; then
    git -C "$SRC_DIR" reset --quiet --hard origin/main
  else
    echo "warning: [KiriToru] git fetchに失敗しました。既存のソースで続行します" >&2
  fi
else
  git clone --quiet "$REPO_URL" "$SRC_DIR"
fi

COMMIT="$(git -C "$SRC_DIR" rev-parse HEAD)"

# 証明書は手動で作成する（初回のみ。手順はbin/manual.shで案内）。見つからなければアドホック署名にフォールバックする
if security find-identity -v -p codesigning 2>/dev/null | grep -q "\"$SIGN_IDENTITY_NAME\""; then
  export KIRITORU_SIGN_IDENTITY="$SIGN_IDENTITY_NAME"
else
  echo "warning: [KiriToru] 証明書\"$SIGN_IDENTITY_NAME\"が見つからないためアドホック署名でビルドします。再ビルドのたびに画面収録の許可が外れます（KiriToruのREADME参照）" >&2
fi

STAMP_CONTENT="$COMMIT ${KIRITORU_SIGN_IDENTITY:-adhoc}"

if [[ -d "$APP_DEST" ]] && [[ "$(cat "$STAMP" 2>/dev/null || true)" == "$STAMP_CONTENT" ]]; then
  echo "[KiriToru] up to date (commit ${COMMIT:0:7})"
  exit 0
fi

if pgrep -x KiriToru >/dev/null 2>&1; then
  echo "warning: [KiriToru] 起動中です。インストール後は再起動してください" >&2
fi

(cd "$SRC_DIR" && ./scripts/build.sh)

rm -rf "$APP_DEST"
ditto "$SRC_DIR/build/KiriToru.app" "$APP_DEST"
echo "$STAMP_CONTENT" > "$STAMP"

echo "[KiriToru] installed to $APP_DEST (commit ${COMMIT:0:7})"
