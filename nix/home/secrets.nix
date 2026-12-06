{ lib, config, dotfiles, pkgs, ... }:
let
  hd = config.home.homeDirectory;
in {
  home.packages = [ pkgs._1password-cli ];

  # 公開鍵は秘密ではないので、symlinkで配置する
  home.file = lib.genAttrs
    (map (name: ".ssh/keys/${name}.pub") [ "hobigon-k8s-master" "hobigon-k8s-worker" "hobigon-wsl" ])
    (path: { source = "${dotfiles}/${path}"; });

  home.activation.sshSetup = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "${hd}/.ssh/keys"
    chmod 700 "${hd}/.ssh"
    chmod 700 "${hd}/.ssh/keys"
  '';

  # SSH秘密鍵・commit署名鍵・各種credentials（ssh-config/aws-credentials/kube-config/
  # deck-credentials）の1Passwordからの取得は、ここ（home.activation、sudo darwin-rebuild
  # switch配下）では行わない。1Password CLIのdesktop app統合（biometric認可）は単一の
  # ターミナルセッションにスコープされる仕様で、sudo経由（sudo -uでの同一ユーザーへの
  # 切り替えも含む）だと新しいセッションとして扱われ「no active session found」で失敗する。そのため
  # `bin/import-secrets.sh`として切り出し、`make nix-apply-hobby`がsudoの外（通常の
  # ユーザーセッションのまま）で呼ぶ。詳細はAGENTS.mdの「1Password Secrets Management」を参照。
}
