#!/bin/zsh

setopt err_exit pipe_fail no_unset

if [[ ! -x /opt/homebrew/bin/brew ]]; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
# Apple SiliconのHomebrewは自動でPATHに入らないため
eval "$(/opt/homebrew/bin/brew shellenv)"

if [[ ! -d "/Applications/1Password.app" ]]; then
  brew install --cask 1password
fi
echo 'Please setup 1Password.'
read -r STDIN'?First, please sign in. [ENTER]: '
read -r STDIN'?Second, please enable SSH Agent and CLI integration. [ENTER]: '
read -r STDIN'?Last, please add "ssh-keys" to .config/1Password/ssh/agent.toml as needed. [ENTER]: '

## Nixがssh configを管理するまでの暫定設定
mkdir -p "$HOME"/.ssh
if [[ ! -e "$HOME"/.ssh/config ]]; then
  cat <<'SSH_EOF' > "$HOME"/.ssh/config
Host *
  IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
SSH_EOF
fi

## Nixでは管理しないgit configのテンプレート（.git-config/configからincludeされる）
mkdir -p "$HOME"/.config/git
if [[ ! -e "$HOME"/.config/git/local ]]; then
  cat <<'GIT_EOF' > "$HOME"/.config/git/local
# modeごとの上書き用設定
# 例: workモードでcommitのemailを変える
[user]
  name = yyh-gl
  email = you@example.com
GIT_EOF
fi

if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install
  read -r STDIN'?Please finish installing Command Line Tools. [ENTER]: '
fi
# Command Line Toolsだけならライセンス同意は不要なため
if [[ -d /Applications/Xcode.app ]]; then
  sudo xcodebuild -license accept
fi

echo "Done. If you cloned over HTTPS, switch the remote to SSH: git remote set-url origin git@github.com:yyh-gl/dotfiles.git"
