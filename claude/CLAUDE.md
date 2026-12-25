# 日本語テキストの書き方

日本語文中の英単語や数値の前後にスペースを入れない。

- NG: 「あそこにいるのは Bob である」
- OK: 「あそこにいるのはBobである」
- NG: 「みかんが 1 つ落ちている」
- OK: 「みかんが1つ落ちている」

# sandbox下でのコマンドの書き方

- `gh`・`docker`・`hunk session`・`./gradlew`・`go test`・`rex`は、1回の呼び出しに含まれるすべてのコマンドがsandbox.excludedCommandsに一致したときだけsandbox外で動く。パイプ・`;`・`&&`でほかのコマンドとつながない。絞り込みは`--jq`・`-q`などコマンド自身のオプションで行う。`rex`はunixドメインソケット経由でサーバーと通信するため、除外しないと`connect: operation not permitted`で失敗する
- Goのテストは`make test`ではなく`go test ./...`を直接実行する（`make`経由はsandbox内で動き、`httptest.NewServer`などが`bind: operation not permitted`で失敗する）。前置してよい環境変数は`APP_ENV=test`だけで、ほかの変数を付けるとsandbox内になる。別ディレクトリのモジュールは`cd`せず`go test -C <dir> ./...`とする
- `$(...)`・ファイルへのリダイレクト・`cd`を含めない。必要な値は先に別の呼び出しで取得し、リテラルで渡す。`2>&1`だけなら問題ない
- SSHリモートとの`git fetch`・`git pull`・`git ls-remote`はsandbox内では失敗する。試さずに、ユーザーへ`! git pull`などでの実行を依頼する
