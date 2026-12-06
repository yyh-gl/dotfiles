{ dotfiles, lib, ... }:
let
  # pi/<kind>/直下のディレクトリをすべて~/.pi/agent/<kind>/<名前>へ個別にsymlinkする
  # pi/skills・pi/extensionsのどちらかがまだgitに追跡されていない（ディレクトリが存在しない）場合でも評価が落ちないようにする
  linkEntries = kind:
    let dir = "${dotfiles}/pi/${kind}";
    in lib.optionalAttrs (builtins.pathExists dir) (lib.mapAttrs' (name: _: lib.nameValuePair ".pi/agent/${kind}/${name}" { source = "${dir}/${name}"; })
      (lib.filterAttrs (_: type: type == "directory") (builtins.readDir dir)));
  # sbxが作成時に配置するkit同梱ファイルを、ホストでも同じ設定として使う。
  # 旧キー名を含まないため、Piのキーバインド移行による書き込みは発生しない。
  keybindingsFile = "${dotfiles}/pi/sbx-mixins/base/files/home/.pi/agent/keybindings.json";
in {
  home.file = linkEntries "skills" // linkEntries "extensions"
    // lib.optionalAttrs (builtins.pathExists keybindingsFile) {
      ".pi/agent/keybindings.json".source = keybindingsFile;
    };

  # sbx（Docker Sandbox）内のPiからのクリップボードコピーは既定で無効。
  # sbxはNixパッケージではなくHomebrew caskで入るため、PATHを明示する
  home.activation.sbxClipboard = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    export PATH="/opt/homebrew/bin:$PATH"
    sbx settings set clipboard.textCopy true || echo "warning: sbx settings set clipboard.textCopy failed, skipping" >&2
  '';
}
