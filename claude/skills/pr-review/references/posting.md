# pendingレビューの作成

Step 4で「コメントする」になった指摘を、1つのpendingレビュー（下書き状態のレビュー）としてPRに作成する。pendingレビューは作成したユーザーにしか見えず、ユーザーがGitHub上で提出するまでPRの作者には通知されない。

GitHubの「Create a review for a pull request」（`POST /repos/{owner}/{repo}/pulls/{pull_number}/reviews`）で、`event`を指定しないとpendingになる。`comments[]`の各要素には`path`・`body`・`line`・`side`を指定できるが、ファイル単位のコメント（`subject_type: file`）は指定できない（[REST API endpoints for pull request reviews](https://docs.github.com/en/rest/pulls/reviews)）。そのため、投稿位置ごとに次のとおり振り分ける。

| 投稿位置（4段判定） | 置き場所 |
|---|---|
| 段1: HEAD側の行（RIGHT） | `comments[]`の行コメント（`side: "RIGHT"`） |
| 段2: BASE側の削除行（LEFT） | `comments[]`の行コメント（`side: "LEFT"`） |
| 段3: ファイル単位 | レビュー本文（`body`）に、ファイルパスを見出しにして書く |
| 段4: PR全体 | レビュー本文（`body`）に書く |

## 1. 最終確認

コメントする指摘を一覧にする（ID・投稿先・文面）。そのうえでAskUserQuestionで「これらN件を、PR #<n>のpendingレビューとして作成しますか？（提出はGitHub上で自分で行います）」と1回だけ確認する。選択肢は「作成する」「作成しない」。「作成しない」なら何も投稿せず、一覧を最終報告に残して終わる。

## 2. PRの先端が動いていないか確認する

```bash
gh pr view <n> --json headRefOid,state -q '.headRefOid + " " + .state'
```

- `state`が`OPEN`でなければ、作成せずにその旨を伝えて終わる
- `headRefOid`がレビューした`HEAD`と違えば、レビュー後にPRへコミットが追加されている。行番号はレビューした`HEAD`のもので、GitHub上では古い版へのコメント（outdated）として表示されうる。「レビューした版に対して作成する」「作成せずに終える（`/pr-review`をやり直す）」をAskUserQuestionで確認する。どちらの場合も`commit_id`はレビューした`HEAD`のまま変えない（行番号と版を食い違わせないため）

## 3. 既存のpendingレビューを確認する

GitHubの画面では、1人のユーザーが1つのPRに持てる下書きレビューは1つまでで、既にあるとAPIでの作成も失敗すると考えられる（公式ドキュメントに明記はない）。作成を試す前に確かめる。

```bash
gh api repos/<owner>/<repo>/pulls/<n>/reviews --paginate --jq 'map(select(.state == "PENDING").id)'
```

`--paginate`ではページごとに配列が1つずつ出力される。pendingレビューは作成した本人にしか返らないため、どれかの配列にIDがあれば、それはユーザー自身のものである。その場合は作成せず、「GitHub上で既存の下書きレビューを提出するか破棄してから、もう一度依頼してください」と伝えて止まる（REST APIでは既存のpendingレビューにコメントを追加できないため）。ユーザーが対処したと言ったら、この手順3からやり直す。確認済みの内容は状態ファイルに残っているので、Step 4はやり直さない。

## 4. JSONを書く

スクラッチパッドディレクトリに`pr-review-pr<n>-<HEADの短SHA>-review.json`を`Write`ツールで書く（リダイレクトは使わない）。

```json
{
  "commit_id": "<レビューしたHEADのフルSHA>",
  "body": "<段3・段4のコメント。なければこのキーごと省く>",
  "comments": [
    { "path": "<path>", "line": <行番号>, "side": "RIGHT", "body": "<文面>" }
  ]
}
```

- `event`キーは書かない（書くとpendingではなく即時の提出になる）
- `body`は、段4の文面を先に、段3の文面を`` ### `<path>` ``の見出しの下に並べる。段3・段4が0件なら`body`キーを省く
- `comments`が0件なら空配列にする
- 文面の改行・`"`・`\`はJSONの文字列としてエスケープする

書いたら、JSONとして正しいかを確かめる。

```bash
jq empty <JSONの絶対パス>
```

## 5. 作成する

```bash
gh api repos/<owner>/<repo>/pulls/<n>/reviews --method POST --input <JSONの絶対パス>
```

成功すると、レビューの`id`・`state`（`PENDING`）・`html_url`が返る。`state`が`PENDING`であることを確かめる。

失敗（422など）したら、エラーメッセージをそのままユーザーに伝える。行コメントの位置（差分の外の行を指しているなど）が原因らしいときは、「行コメントをすべてレビュー本文へ移して作り直す」「作成せずに終える」をAskUserQuestionで確認する。作り直すのは1回までにする。

## 作成後

ユーザーに次を伝える。

- 作成したpendingレビューの`html_url`
- 提出の手順: PRの「Files changed」タブで、下書きのコメントを確認・編集し、「Finish your review」（または「Submit review」）からComment／Approve／Request changesを選んで提出する。提出するまで作者には通知されない
- 段3・段4のコメントはレビュー本文に入れたこと。提出の画面で本文が表示されない場合に備えて、その文面を最終報告にも載せる（APIで作ったpendingレビューの本文が提出画面に引き継がれるかは確認していないため）
