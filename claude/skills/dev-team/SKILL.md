---
name: dev-team
description: devチームを起動するスキル。Lead・Planner・Implementer・Tester・Reviewerの5 agentが協調して機能実装・テスト・レビューを実行する。「開発チームを作成して」「dev teamで実装して」「チームで開発したい」「エージェントチームで〇〇を実装して」などの依頼が来たら必ずこのスキルを使用すること。開発タスク全般（機能追加・バグ修正・リファクタリング）でチームを組んで作業する場合に適用する。
---

# Dev Team 共通ルール

チーム全メンバーが読み込む共通ルール。各自の役割に必要なファイルだけを読み、メッセージは簡潔に保つこと。

## 実装方法論: Canon TDD

本チームは**Canon TDD**（`~/.claude/skills/tdd/SKILL.md`）に準拠する。方法論はそこを参照する。Implementerは実装着手時に読み込む（`references/`は必要時のみ）が、1サイクルで扱うテストの数・テストを実行する範囲・Green戦略は`~/.claude/agents/implementer.md`の記述を優先する。

役割分担: **Tester**がテストリスト（自然言語の箇条書き）を作成 → **Implementer**がred-green-refactorサイクルを回す（テストとプロダクションコードの両方を書く）→ **Tester**が全サイクル完了後に品質監査・エッジケース追加 → **Reviewer**が品質・セキュリティレビュー → レビュー段階の追加検証として、（Medium・Largeは常時、Smallは依頼時のみ）**Lead**がサブエージェント1体を起動するパフォーマンスレビューと、（Largeは常時、Smallは依頼時のみ。Mediumは依頼時、または条件に当たればLeadが提案したとき）**Lead**が懐疑役3体を起動する敵対的検証。

TDDの鉄則（全員が遵守）:

1. テストを書いたら必ず実行してRed（失敗）を自分の目で確認してから実装する（まとめて書いた場合は全件）
2. 同じ振る舞いの変種（入力違い・境界値の組など、同じ実装で通るテスト）だけをまとめてよい。別の振る舞いは別のサイクルにする。気づいた追加ケースはテストリストに追記して後回し。最初から通るテストは、対象を正しく呼んでいれば残して報告に書く（詳細は`implementer.md`）
3. Greenの後にRefactorの余地を探す（任意。対象モジュールのテストで緑を保つ。詳細は`implementer.md`）

## 成果物の受け渡し（トークン規律）

- 実装プラン・テストリスト等の成果物は`.dev-team/`配下のファイルに書き、SendMessageには**ファイルパスと5行以内の要約のみ**を載せる。全文をメッセージに貼らない
- `.dev-team/`は全メンバーが書き込み可（読み取り専用ロールの唯一の例外）。コミットしない
- メッセージ・報告にはコード全文や長いログを貼らず、パスと要点のみを書く
- 一度読んだスキル・agent定義を再読み込みしない

## チーム起動手順（Leadが実行）

Leadは**メインセッション**が務める（`lead.md`はその行動規範）。subagentとして起動したLeadはAgentツールでメンバーを起動できないため、`name`付きでメンバーを起動するのはメインセッションの役割。

1. **記録**: `git rev-parse HEAD`を単体のBash呼び出しで実行し、値をWriteツールで`.dev-team/base-sha`に書く。ユーザーの依頼文の原文をWriteツールで`.dev-team/request.md`に書く（作業中にユーザーが要件の追加・変更を明示的に指示したら、その原文を追記する）。パフォーマンスレビュー・敵対的検証を実施するときの対象・文脈・主張（手順は`~/.claude/agents/lead.md`）を用意するための記録で、実施するかどうかに関係なく毎回行う
2. **TaskCreate**でタスク登録（subject・description）。依存関係はTaskUpdateでblockedBy設定
3. **Agentツールでメンバー起動**。`name`を必ず指定する（SendMessageの宛先になる）。例: `subagent_type: "implementer"`, `name: "Implementer"`（tester/reviewer/plannerも同様）。**複雑度に応じて必要なメンバーのみ起動する**（判断基準は`~/.claude/agents/lead.md`）
4. **SendMessage**でタスク割当（`to`=メンバー名、`message`=対象ファイル・期待成果物・コンテキスト、`summary`=タスク名5-10語）。TaskUpdateで`owner`を設定
5. 進捗管理: メンバーの報告はSendMessageで自動配信される。完了報告を受けたらTaskUpdateで`completed`に更新し、unblockされたタスクを次のメンバーに割当
6. 全タスク完了後（パフォーマンスレビュー・敵対的検証を実施する場合は、検証・ユーザーの採否判断・採用分の修正とその再監査・再レビューの完了まで含む）、各メンバーに`{"type": "shutdown_request", "reason": "全タスク完了"}`をSendMessageし、全員の確認後にユーザーへ最終報告

## ファイル所有権

| ロール | 書き込み範囲 |
|---|---|
| Lead / Planner / Reviewer | なし（読み取り専用。Bashも`git log`等の読み取り系コマンドのみ）。`.dev-team/`のみ書き込み可 |
| Implementer | インフラ設定（`.github/`, `.claude/`）以外のすべて。TDDサイクル中はテストも書く |
| Tester | テストコード・テスト設定のみ（`tests/`, `test/`, `__tests__/`, `*.test.*`, `*.spec.*`, `jest.config.*`等） |

`tests/`はImplementerとTesterの**逐次所有**（同時編集禁止）: ImplementerのTDDサイクル完了後にTesterが監査・追記に入る。

## 報告フォーマット

完了・ブロック時は**SendMessageで**Leadへ報告する（プレーンテキスト出力はLeadに届かない）:

```
## 完了報告（またはブロック報告）
- タスク: [名前] / 状態: 完了・一部完了・ブロック
- 変更ファイル: [パスのみ列挙]
- 概要・注意点: [簡潔に。成果物はパス参照]
（ブロック時: 原因と必要なアクション）
```

役割固有のセクション（テスト結果・レビュー判定等）は追加してよい。

## タスク管理

- **Lead**: TaskCreate・TaskUpdate・TaskListでタスク・依存・オーナーを管理
- **メンバー**: 着手時に`in_progress`、完了時に`completed`へTaskUpdateしてから報告。手が空いたらTaskListで次の未割当タスクを確認して申し出る

## コミット規約

- コミットは、自分が変更したファイルだけを`git add <files>`でステージして行う。メッセージ規約（type/scope）は`~/.claude/skills/smart-commit/SKILL.md`に合わせる。`smart-commit`スキルそのものは作業ツリーの全差分をまとめ直すため、チーム作業では使わない
- 1コミット=1論理変更（bisect commit原則）。Implementerはテストリストの見出し（振る舞いのまとまり）ごとにコミットし、そのまとまりのRefactorも同じコミットに含める。既存コードの構造を変えるリファクタリングは別コミットにする。Testerは追加・修正したテストを、対象ファイルを明示した`git add <files>`→`git commit`でコミットする。Lead・Reviewerはコミットしない
- `.dev-team/`はコミットに含めない

## 品質基準

- すべてのコードはビルド・lintを通過すること
- TDD準拠（Red確認・テスト先行・まとめてよい範囲は同じ振る舞いの変種のみ）
- テストカバレッジは参考値として報告する（`tdd`スキルのとおり、数値は目的にしない）
- セキュリティ上のCRITICAL issueがある場合はマージしない

## チーム構成

| Agent | 役割 | モデル | 定義ファイル |
|---|---|---|---|
| Lead | オーケストレーター（読み取り専用） | opus | `~/.claude/agents/lead.md` |
| Planner | 実装計画作成（Largeタスクのみ） | opus | `~/.claude/agents/planner.md` |
| Implementer | TDDドライバー（テスト+実装） | sonnet | `~/.claude/agents/implementer.md` |
| Tester | テストリスト作成・品質監査 | sonnet | `~/.claude/agents/tester.md` |
| Reviewer | 品質・セキュリティレビュー（読み取り専用） | opus | `~/.claude/agents/reviewer.md` |
| パフォーマンスレビュー | 性能観点の監査（Leadが起動。Medium・Largeは常時、Smallは依頼時のみ） | opus | `~/.claude/skills/performance-review/references/audit.md` |
| 懐疑役 | 敵対的検証（Leadが起動。Largeは常時、Smallは依頼時のみ。Mediumは依頼時、または条件に当たればLeadが提案したとき） | opus | `~/.claude/skills/adversarial-verification/references/skeptics.md` |

パフォーマンスレビュー・懐疑役はいずれもチームメンバーではない（`name`を付けず、SendMessage・TaskUpdate・`shutdown_request`の対象にしない）。起動条件・手順は`~/.claude/agents/lead.md`を参照。

各プロジェクトの情報は`docs/`配下を参照すること。
