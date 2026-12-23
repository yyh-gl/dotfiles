---
name: design-principles
description: 設計の食い違いの記録を原則に蒸留する。ユーザーが`/design-principles`とスラッシュコマンドの形で明示的に入力した場合にのみこのスキルを使用すること。「原則をまとめて」「学んだことを反映して」のような自然言語での依頼や、ponder・dev-teamの作業中から推測して起動してはならない。`/design-principles`という明示的なコマンド入力がトリガーの唯一の条件。
disable-model-invocation: true
model: opus
effort: high
---

# 原則への蒸留

AIの設計案にユーザーが「こうじゃなくてこうしたい」と言った記録（`~/workspaces/github.com/yyh-gl/dotfiles/design-principles-records/`）を、`/ponder`・dev-teamが必要なときに読む原則（1原則1スキルの`claude/skills/principle-<id>/SKILL.md`）にまとめる。記録を効かせる側の手順は`~/.claude/skills/design-principles/references/apply-and-record.md`を参照（このスキルからは読まなくてよい）。

原則はPUBLICリポジトリのdotfilesにコミットされ、公開される。記録は公開しない。

## 手順

1. **場所を確かめる**: dotfilesリポジトリのルートで実行する。カレントディレクトリに`claude/skills/design-principles/`がなければ、dotfilesで起動し直すよう伝えて終わる。`~/.claude/skills/`は`make nix-apply-*`で配備されたコピーで、最新とは限らず書き込みもできないため、原則の読み書きには使わない。
2. **読む**: `claude/skills/principle-*/SKILL.md`と、`~/workspaces/github.com/yyh-gl/dotfiles/design-principles-records/`のうち`status`が`pending`・`held`の記録を全部読む。記録はgitの無視対象で`rg`では見つからないため、`grep -lE '^status: (pending|held)' ~/workspaces/github.com/yyh-gl/dotfiles/design-principles-records/*.md`で探す。対象の記録がなければ、そう伝えて終わる。
3. **案を作る**: 記録を見比べ、次のいずれかの案を作る。
   - **追加**: 同じ考え方を示す記録が2件以上ある。または、1件でもユーザーの理由そのものが一般的な方針として述べられている
   - **変更・統合・削除**: 既存の原則を直す、複数の原則を1つにまとめる、当てはまらなくなった原則を消す
   - **保留**（`held`）: 根拠が足りないが、今は原則にしない
   - **見送り**（`dismissed`）: そのプロジェクトだけの事情など、原則にしないと決めるもの

   `contradicts`が付いた記録があれば、その原則の変更・例外の追記・削除を必ず検討する。原則が20件を超えるときは、追加より先に統合・削除を検討する（このスキルが蒸留のたびに全リーフの全文を読むため。20は目安）。
4. **確認する**: 追加・変更・統合・削除は、公開される`SKILL.md`の全文と根拠の記録の要約を見せ、`AskUserQuestion`で1件ずつ採否を聞く。保留・見送りは一覧にして1回だけ確認する。
5. **反映する**: 承認された分だけ`claude/skills/principle-<id>/SKILL.md`を作成・編集・削除し、対象にした記録の`status`を更新する（`distilled`・`held`・`dismissed`。却下されたものは`pending`のまま残す）。
6. **検証してステージする**: `make check-agent-config`を通し、変えた`claude/skills/principle-<id>`だけを`git add -A <パス>`でステージする（コミットはしない）。ユーザーに、`make nix-apply-hobby`（仕事PCでは`make nix-apply-work`）を実行すると次の設計から効くことを伝える。Claude Codeの再起動は要らない。
7. **固有の事情を案内する**: 見送った記録がそのプロジェクト固有の事情によるものなら、そのプロジェクトの`AGENTS.md`などに書く文案を示す（自動では書かない）。

## 原則の書式（`claude/skills/principle-<id>/SKILL.md`）

```markdown
---
name: principle-<id（英小文字kebab-case）>
description: <どんな設計の分岐で使うか>
disable-model-invocation: true
---

# <原則を1文で>

- 理由: <なぜそうするか>
- 例外: <当てはまらない場合。なければ「なし」>
```

- `description`は必ず1行で書く。ponder・dev-teamは、この行だけを索引として読んで使うかどうかを決める。本文に同じ内容を繰り返さない
- `disable-model-invocation: true`は必須。外すと、すべてのセッションのスキル一覧に`description`が載る
- 適用に役立つときだけ、本文の後ろに`## Why`・`## Pattern`・`## 例`を足してよい
- 根拠にした記録のファイル名や内容は書かない。記録の側にも、どの原則になったかは書かない
- プロジェクト名・顧客名などの固有名詞や、特定のプロジェクト・仕事を思わせる具体的な状況は、例も含めて書かない。一般化して書く

## 完了条件

- 承認した原則だけが`claude/skills/principle-*/`にあり、`make check-agent-config`が通る
- 変えた原則が`git add`されている
- 対象にした記録の`status`がすべて`pending`以外になっている（却下分を除く）
- 原則に、固有名詞・特定のプロジェクトを思わせる状況・記録への参照が入っていない
