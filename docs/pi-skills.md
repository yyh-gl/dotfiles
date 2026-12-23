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
| sandboxによる通信の拒否 | sbxのネットワーク制限（OpenRouterのみ）。依存関係の脆弱性auditが通信できなければ、失敗させずに「未実施」と報告する |
| `claude/CLAUDE.md`のsandbox下のコマンドの書き方 | 参照しない（Pi・sbxには当てはまらない） |
| `Claude-Session`・`Co-Authored-By: Claude`のトレーラー | 「エージェント名などのメタデータのトレーラーを付けない」 |

## dev-team

- 敵対的検証は、懐疑役3体をサブエージェントとして並列に起動する代わりに、同じセッションがパフォーマンス監査のあとに3観点を順に演じる。各観点の結果は`.dev-team/skeptic-claims.md`・`skeptic-breakage.md`・`skeptic-operations.md`に書く。統合HTMLと最終報告に「作成時の文脈から独立していない」と明記し、独立した検証が必要なら新しいPiセッションで`/skill:adversarial-verification`を実行するよう案内する
- プラン作成（Medium・Large）は、Claude版がSkillツールで`ponder`を呼び出すのに対し、Piの`skill-subagent`拡張はユーザーがテキストで明示入力した`/skill:<name>`だけを検出して別プロセスのサブエージェントを起動する仕組み（`pi.on("input", ...)`）で、dev-teamのフロー内からエージェントが動的に呼び出す経路がない。そのため懐疑役と同じ対処で、同じセッションが`../ponder/SKILL.md`を読み込んで指示どおりに演じる（`references/plan.md`の「ponderへの委譲」）
- 記録の最初に`.dev-team/.gitignore`（中身は`*`）を作る
- `references/self-review.md`の実機確認は、Claude Codeに組み込みの`run`スキル（移植元のソースがない）の代わりに、`bash`でCLI・サーバーを動かす手順を書いている。ブラウザの画面は未実施にする
- コミットが失敗したら（コンテナ内でgitの身元が未設定など）止まって報告する
- `references/test-audit.md`はClaude版と同一
- `disable-model-invocation`のdescription（Mediumで敵対的検証を提案する理由）は、Claude版の「懐疑役3体がopusで動くため、通常レビューの3〜10倍のトークンを使う」から「3観点を同じセッションで順に行うため、通常のレビューの数倍のトークンとコンテキストを使い、長いループでは圧縮が起きやすい」に書き換えている
- `git rev-parse HEAD`が失敗する（初回コミットがないリポジトリ）場合は、`git commit --allow-empty`で空コミットを作ってから記録し直す
- Claude版が参照する`design-principles`スキル（原則の読み込み・食い違いの記録）は、Pi版には組み込んでいない（意図的な差分）。Piが動くDocker Sandboxのコンテナから見えるのは、起動したディレクトリと`pi/skills`・`pi/extensions`だけで、ほかのリポジトリで起動すると、原則（`claude/skills/principle-*/`）も記録（`design-principles-records/`）も見えないため。dotfilesで起動したときは両方とも見えるが、Pi版のスキルは参照しない

## performance-review

- 対象はブランチ・コミット範囲だけ。PR番号・URLを渡されたら、ホストで`git fetch origin +pull/<n>/head:pr-<n>`してブランチ名で渡し直すよう案内して止まる（`+`はforce-push後の再実行に備えたもの）。PRコメント案は作らない（コンテナ内では`gh`も`git fetch`も動かないため）
- レポートはリポジトリのルート直下の`.pi-reviews/`に書き、先に中身が`*`の`.gitignore`を置く
- `references/audit.md`は、dev-teamから使う場合の順序（パフォーマンス監査→懐疑役の3観点）をPi版に合わせている
- descriptionと「目的」の他スキルとの比較（`/code-review`・`adversarial-verification`・`service-launch-check`）を、Piに存在するものだけに絞っている。`disable-model-invocation: true`はClaude版と同じく残している

## adversarial-verification

- 懐疑役の3観点を、メインセッションが「主張の反証→壊れ方→運用・互換性」の順に1つずつ演じる（`references/skeptics.md`の「懐疑役を演じる」）。各観点の結果をファイルに書いてから次に進み、作成時の経緯・作業ファイル・前の観点の結果は読み返さない
- レポートに「同じセッションによる検証で、作成時の文脈から独立していません」を入れる。作成時とは別の新しいセッションで実行したときだけ省いてよい
- 対象・出力先はperformance-reviewと同じ（ブランチ・コミット範囲だけ、`.pi-reviews/`。ホストでの`git fetch`案内も同じく`+`付き）。ブランチ名として渡し直したPRでは、自動検出した`BASE`がPRの実際のベースと食い違うことがある旨の注記がある
- 懐疑役が読む`git show HEAD:<path>`・`BASE:<path>`の`HEAD`・`BASE`は、呼び出し元がStep 1で解決済みの値を指す（gitの参照としての文字どおりの`HEAD`ではない）ことを明記している
- Piにない`/code-review`・`/security-review`・`codex-review`との比較は書いていない。`disable-model-invocation: true`はClaude版と同じく残している

## smart-commit

- gitleaksによる機械チェック（Claude版のStep 5、fail-closed）を外し、目視チェックだけで進める。報告に「gitleaksによる機械チェックは未実施（目視チェックのみ）」と書く
- `.dev-team/`・`.pi-reviews/`・`docs/plans/`配下は、未追跡として見えていてもコミット対象から外す（`docs/plans/`はホストのグローバルgitignoreの対象だが、サンドボックス作成後に新しく作られたファイルにはその無視判定が適用されないため、コンテナ内では未追跡として見える）
- コミットが失敗したら止まって報告する

## pr-review（移植していない）

`claude/skills/pr-review/`はPiに移植していない。懐疑役をサブエージェントとして並列に起動することと、`gh`でPRを取得してpendingレビューを作ることが前提で、どちらもsbx内では動かないため（下のTODOの3・4がそろえば移植を検討する）。そのため、Claude版の`adversarial-verification`（`SKILL.md`・`references/skeptics.md`）・`performance-review`（`SKILL.md`・`references/audit.md`）・`dev-team/references/self-review.md`にある「`/pr-review`から参照される」旨の注記は、Pi版には書いていない（意図的な差分）。

## 後で強化すること（TODO）

1. **Pi版smart-commitのgitleaks**: 機械チェックを戻す。pi-kitイメージにgitleaksがあるかを確かめ、なければsbxへの導入方法（mixinなど）を検討する
2. **sbx内のgitの身元**: コンテナ内でコミットできなかった場合に、base mixinの`files/home`へのgit設定（`user.name`・`email`。署名鍵は渡さない）の追加などで対処する
3. **独立した懐疑役**: Pi公式のsubagent例のextension（`examples/extensions/subagent/`。並列実行は最大8タスク・同時4）を取り込み、懐疑役を別プロセスで並列に動かす
4. **PRを対象にする機能**: sbxでの`gh`の導入・認証とGitHubへの通信許可を用意し、PRの対象解決とPRコメント案を戻す
5. **git worktree・サブディレクトリでの起動**: `pi()`がマウントするのは起動時の`$PWD`だけで、worktreeの`.git`（親リポジトリの`.git/worktrees/<name>`を指すファイル）やリポジトリのサブディレクトリの親`.git`は解決できない（[Docker Sandboxesのgitワークフロー](https://docs.docker.com/ai/sandboxes/workflows/git/)で確認済み）。現状は各スキルの記述で注意を促すだけで、技術的な対処（親リポジトリ・gitdirの追加マウントなど）はしていない
6. **design-principlesの移植**: 原則の索引を読んで該当するリーフだけを開く手順をPi版のponder・dev-teamに加える。`pi()`関数に、原則（読み取り専用）と`design-principles-records/`（読み書き可能）を追加workspaceとしてマウントし、既存の`pi-*`サンドボックスをすべて`sbx rm -f`で作り直す必要がある。OpenRouter経由のモデルに他プロジェクトの設計の背景が渡ることの是非も、移植前に判断する。Claude版で役に立つと確かめてから着手する
