---
name: design-principles
description: 設計の食い違いの記録を原則に蒸留する。ユーザーが`/design-principles`とスラッシュコマンドの形で明示的に入力した場合にのみこのスキルを使用すること。「原則をまとめて」「学んだことを反映して」のような自然言語での依頼や、ponder・dev-teamの作業中から推測して起動してはならない。`/design-principles`という明示的なコマンド入力がトリガーの唯一の条件。
disable-model-invocation: true
model: opus
effort: high
---

# 原則への蒸留

AIの設計案にユーザーが「こうじゃなくてこうしたい」と言った記録（`~/.local/share/design-principles/records/`）を、`/ponder`・dev-teamが設計の開始時に読む原則（`~/.local/share/design-principles/principles.md`）にまとめる。記録を効かせる側の手順は`~/.claude/skills/design-principles/references/apply-and-record.md`を参照（このスキルからは読まなくてよい）。

## 手順

1. **読む**: `~/.local/share/design-principles/principles.md`と、`records/`のうち`status`が`pending`・`held`の記録を全部読む。対象がなければ、そう伝えて終わる。
2. **案を作る**: 記録を見比べ、次のいずれかの案を作る。
   - **追加**: 同じ考え方を示す記録が2件以上ある。または、1件でもユーザーの理由そのものが一般的な方針として述べられている
   - **変更・統合・削除**: 既存の原則を直す、複数の原則を1つにまとめる、当てはまらなくなった原則を消す
   - **保留**（`held`）: 根拠が足りないが、今は原則にしない
   - **見送り**（`dismissed`）: そのプロジェクトだけの事情など、原則にしないと決めるもの

   `contradicts`が付いた記録があれば、その原則の変更・例外の追記・削除を必ず検討する。原則が20件を超えるときは、追加より先に統合・削除を検討する（蒸留のたびに全文を読むため。20は目安）。
3. **確認する**: 追加・変更・統合・削除は、原則の全文と根拠の記録の要約を見せ、`AskUserQuestion`で1件ずつ採否を聞く。保留・見送りは一覧にして1回だけ確認する。
4. **反映する**: 承認された分だけ`~/.local/share/design-principles/principles.md`に書き、対象にした記録の`status`を更新する（`distilled`・`held`・`dismissed`。却下されたものは`pending`のまま残す）。
5. **固有の事情を案内する**: 見送った記録がそのプロジェクト固有の事情によるものなら、そのプロジェクトの`AGENTS.md`などに書く文案を示す（自動では書かない）。

## 原則の書式（`principles.md`の1見出し）

```markdown
## <id（英小文字kebab-case）>: <原則を1文で>

- 適用: <どんな設計の分岐で使うか>
- 理由: <なぜそうするか>
- 例外: <当てはまらない場合。なければ「なし」>
- 根拠: <記録のファイル名（拡張子なし）をカンマ区切り>
```

プロジェクト名・顧客名などの固有名詞は書かない（原則はプランや最終報告に引用され、PRなどに転記されうるため）。

## 完了条件

- 承認した原則だけが`principles.md`にあり、`根拠`のファイル名がすべて実在する
- 対象にした記録の`status`がすべて`pending`以外になっている（却下分を除く）
- `principles.md`に固有名詞が入っていない
