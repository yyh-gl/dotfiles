# Piへ移植したスキル

`pi/skills/`の`dev-team`・`performance-review`・`adversarial-verification`・`smart-commit`は、`claude/skills/`の同名スキルをPi向けに書き換えた移植版である（`pi/skills/tdd/`と違い、無変更のコピーではない）。どちらかのワークフローを変えたら、もう片方にも同じ変更を反映する。その際、以下の意図的な差分は「ずれ」として戻さない。2つの版の一致は機械的には検証していない。

Piは常にsbx（Docker Sandbox）のコンテナ内で動く（AGENTS.mdの「Pi」節）。差分の多くは、コンテナのネットワークがOpenRouterしか通らないこと、ホストのブラウザを開けないこと、ホストのグローバルgitignoreがコンテナにないことから来ている。

## 全スキル共通の読み替え

| Claude版 | Pi版 |
|---|---|
| `AskUserQuestion` | `ask_user_question`。UIのないモードでは、同じ形式を通常のテキストで1問ずつ聞く |
| `Write`・`Read`ツール | `write`・`read` |
| `Agent`（懐疑役の起動） | なし。懐疑役は同じセッションで演じる（adversarial-verificationの節） |
| WebFetch・WebSearchでの接地 | なし。作業ディレクトリ内のライブラリのソースまでで確かめ、確かめられない事実は「未検証」と明記する |
| `! <command>`での実行依頼 | 「ホストの端末で実行するコマンド」として示す（Piの中のコマンドはすべてコンテナ内で動くため） |
| `! open <絶対パス>` | リポジトリのルートからの相対パスと、「ホストの端末でリポジトリのルートから`open <相対パス>`」の案内 |
| スクラッチパッド | 単体レポートは`.pi-reviews/`。コンテナ内で完結する一時ファイルは`$TMPDIR`（未設定なら`/tmp`） |
| `~/.claude/skills/<名前>/...` | skillのディレクトリからの相対パス（`../<名前>/...`）。`references/`配下のファイルでは起点をその場で書く |
| `model`・`effort`のfrontmatter | 付けない。どちらか1つでも`skill-subagent`が呼び出しを横取りし、会話が残らない別プロセスで動くため |

## dev-team

- 敵対的検証は、懐疑役3体をサブエージェントとして並列に起動する代わりに、同じセッションがパフォーマンス監査のあとに3観点を順に演じる。各観点の結果は`.dev-team/skeptic-claims.md`・`skeptic-breakage.md`・`skeptic-operations.md`に書く。統合HTMLと最終報告に「作成時の文脈から独立していない」と明記し、独立した検証が必要なら新しいPiセッションで`/skill:adversarial-verification`を実行するよう案内する
- 記録の最初に`.dev-team/.gitignore`（中身は`*`）を作る
- `references/self-review.md`の実機確認は、Claude Codeに組み込みの`run`スキル（移植元のソースがない）の代わりに、`bash`でCLI・サーバーを動かす手順を書いている。ブラウザの画面は未実施にする
- コミットが失敗したら（コンテナ内でgitの身元が未設定など）止まって報告する
- `references/test-audit.md`はClaude版と同一

## performance-review

- 対象はブランチ・コミット範囲だけ。PR番号・URLを渡されたら、ホストで`git fetch origin pull/<n>/head:pr-<n>`してブランチ名で渡し直すよう案内して止まる。PRコメント案は作らない（コンテナ内では`gh`も`git fetch`も動かないため）
- レポートはリポジトリのルート直下の`.pi-reviews/`に書き、先に中身が`*`の`.gitignore`を置く
- `references/audit.md`は、dev-teamから使う場合の順序（パフォーマンス監査→懐疑役の3観点）をPi版に合わせている

## adversarial-verification

- 懐疑役の3観点を、メインセッションが「主張の反証→壊れ方→運用・互換性」の順に1つずつ演じる（`references/skeptics.md`の「懐疑役を演じる」）。各観点の結果をファイルに書いてから次に進み、作成時の経緯・作業ファイル・前の観点の結果は読み返さない
- レポートに「同じセッションによる検証で、作成時の文脈から独立していません」を入れる。作成時とは別の新しいセッションで実行したときだけ省いてよい
- 対象・出力先はperformance-reviewと同じ（ブランチ・コミット範囲だけ、`.pi-reviews/`）
- Piにない`/code-review`・`/security-review`・`codex-review`との比較は書いていない

## smart-commit

- gitleaksによる機械チェック（Claude版のStep 5、fail-closed）を外し、目視チェックだけで進める。報告に「gitleaksによる機械チェックは未実施（目視チェックのみ）」と書く
- `.dev-team/`・`.pi-reviews/`配下は、未追跡として見えていてもコミット対象から外す
- コミットが失敗したら止まって報告する

## 後で強化すること（TODO）

1. **Pi版smart-commitのgitleaks**: 機械チェックを戻す。pi-kitイメージにgitleaksがあるかを確かめ、なければsbxへの導入方法（mixinなど）を検討する
2. **sbx内のgitの身元**: コンテナ内でコミットできなかった場合に、base mixinの`files/home`へのgit設定（`user.name`・`email`。署名鍵は渡さない）の追加などで対処する
3. **独立した懐疑役**: Pi公式のsubagent例のextension（`examples/extensions/subagent/`。並列実行は最大8タスク・同時4）を取り込み、懐疑役を別プロセスで並列に動かす
4. **PRを対象にする機能**: sbxでの`gh`の導入・認証とGitHubへの通信許可を用意し、PRの対象解決とPRコメント案を戻す
