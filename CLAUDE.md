# CLAUDE.md

@AGENTS.md

This file provides guidance specific to Claude Code (claude.ai/code). Rules that apply to every agent are in AGENTS.md.

## Claude Code

### Managed Settings

- `claude/managed-settings.json`は`nix/darwin/claude-code.nix`のactivation scriptで`/Library/Application Support/ClaudeCode/managed-settings.d/50-dotfiles.json`（root所有、Claude Codeからは書き込み不可）に配置する。絶対に保持したい設定（permissions・hooks・sandbox・envなど。ステータスラインはmod `claude/mods/statusline`）はここに置く。`/model`・`/effort`・plugin installが`~/.claude/settings.json`を丸ごと再生成する既知バグ（[claude-code#22659](https://github.com/anthropics/claude-code/issues/22659)）で消えるため
- `enabledPlugins`・`effortLevel`のようなClaude Code自身が書き換える設定は`~/.claude/settings.json`側に残し、Nixでは管理しない（`extraKnownMarketplaces`は例外でmanaged側）
- 仕事PCでは`/Library/Application Support/`への書き込みがMDMで拒否されることがある。代わりにworkモードに限り`~/.claude/settings.json`にも同じ内容を配備する（機構は`nix/home/claude.nix`のコメント、経緯は`docs/claude-settings.md`を参照）。user層なので、クローンしたリポジトリの`.claude/settings.json`に上書きされうる（managed層ほど強くない）
- `sandbox.excludedCommands`のパターンは`"gh *"`のように`*`の前にスペースを入れる（`"gh*"`は効かない）。`gh`・`docker`・`hunk session *`はsandbox内で動かせないため除外が必須。`./gradlew test *`はsandbox内のネットワーク・ファイルシステム許可を揃えてもテスト実行が実際に失敗したため追加で除外している。`go test *`は`httptest.NewServer`などlocalhostで待ち受けるテストがsandbox内では`bind: operation not permitted`で失敗するため除外している（`APP_ENV=test go test *`は環境変数の前置が`go test *`に一致しないための追加。`make test`は対象外）。`rex *`はunixドメインソケット経由でサーバーと通信するコマンド（`rex window rename`など）がsandbox内では`connect: operation not permitted`で失敗するため除外している。1回の呼び出しに含まれるすべてのコマンドが一致したときだけsandbox外になるので、パイプ・`;`・`$(...)`・リダイレクト・`cd`を付けると丸ごとsandbox内で動き失敗する。ClaudeにHunk・`gh`・`docker`・`./gradlew`・`go test`・`rex`を操作させる際は単体コマンドにする（`claude/CLAUDE.md`に指示がある）。この一覧とスペースの規則は`make check-agent-config`で検証している
- permissionsは「deny→ask→allow」の順に評価され、具体性は関係ない。広い`ask`（`Bash(docker*)`など）は具体的な`allow`を打ち消すため、dockerのaskは書き込み・実行系サブコマンドの列挙にしている（Codexの`prompt`との対応も`make check-agent-config`で検証している）。`chmod`はdenyだと作業が止まるため`ask`

経緯・実機で確認した挙動・hunkの除外の詳細は`docs/claude-settings.md`を参照。

### WezTermタブへの待ち状態アイコン表示

`claude/hooks/wezterm-state.sh`が各hookイベントをOSC 1337 SetUserVar（`claude_state`）としてペインのttyへ書き込み、`wezterm.lua`の`format-tab-title`がそれを読んでタブのアイコン・背景色を切り替える。イベント→状態の対応は`wezterm-state.sh`自体を参照。`hooks`に項目を追加・変更する際は、この状態遷移（特に`none`へ戻す経路）を壊さないよう注意する。`find_tty`は`claude/hooks/lib/wezterm-tty.sh`に定義し、`wezterm-notify.sh`と`wezterm-state.sh`が読み込んで共有している。

### mod（`claude/mods/`）

`claude/mods/<名前>/`の各modは`nix/home/claude.nix`の`claudeMods`で`~/.claude/mods/<名前>`へ実ファイルとしてコピーされる。読み込まれるのは`claude/managed-settings.json`の`env.CLAUDE_CODE_PLUGIN_DIRS`に列挙したディレクトリだけなので、modを追加したらこの環境変数にも追記する（`make check-agent-config`が両者の対応を検証する）。`~/.claude/mods`全体は消さないので、手動で置いたmodは残る。

テストは`make test-mods`で回す（`bun test`・`claude plugin validate`・`claude plugin test`）。`hooks/lib/*.spec.ts`がbun用、`hooks/register.test.ts`が`claude plugin test`用で、`claude plugin test`は`*.test.ts`だけを拾う。`bun test`は`.spec.ts`と`.test.ts`の両方を拾い、`register.test.ts`はbunでは動かないため、必ず`bun test claude/mods/prompt-highlight-md/hooks/lib`のようにパスで絞る。CIの`.github/workflows/test-mods.yml`はclaude CLIの導入と認証が要るため`bun test`だけを回す。

modはClaude Code固有の仕組みでCodexに対応する設定はないので、`docs/codex-sandbox.md`は変更していない（意図的な差分）。

### Codex MCPサーバー

`codex-review`スキルは`mcp__codex__codex`を使う。サーバーの登録はNixでは管理していないため、新しいマシンでの登録手順は`bin/manual.sh`に従う（`codex`はHomebrewのcaskで入る）。
