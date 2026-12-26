# Codexのsandbox設定

Claudeの`claude/managed-settings.json`と同じルールをCodexにも適用している。`nix/darwin/codex.nix`のactivation scriptで、system層の`/etc/codex/`へ実ファイルとしてコピーする（Codexは`~/.codex/config.toml`を自分で書き換えるため）。ファイルごとの役割は次のとおり。仕組みの詳細は各ファイルの先頭コメントを参照。

- `codex/requirements.toml` → `/etc/codex/requirements.toml`。Claudeの`managed-settings.json`に相当し、ユーザーが上書きできず、CLIフラグでも外せない。permission profile `dotfiles`・network allowlist・filesystemのdeny・`forbidden`/`prompt`ルール・`allowed_*`の制限（`danger-full-access`やapproval policy `never`への切り替え禁止）を置く
- `codex/managed_config.toml` → `/etc/codex/managed_config.toml`。user層（`~/.codex/config.toml`）より優先される既定値（`approval_policy`・`shell_environment_policy`）。user層に同じ項目を書かない

Claudeの設定を変えたらCodex側も揃える。対応関係と注意点:

- `sandbox.filesystem.allowWrite` → `[permissions.dotfiles.filesystem]`の`write`
- `sandbox.credentials.files`・`permissions.deny`の`Read(...)` → `[permissions.filesystem]`の`deny_read`（ワークスペース外にも効く）
- `sandbox.network.allowedDomains` → `[experimental_network.domains]`（PyPIの`pypi.org`・`files.pythonhosted.org`も含む）。`managed_allowed_domains_only`は、Claudeのallowedが設定間で足し合わされるのに合わせて設定していない
- `sandbox.credentials.envVars` → `managed_config.toml`の`shell_environment_policy.exclude`。`ignore_default_excludes = false`はKEY・SECRET・TOKENを含む変数も除外する意味があるので削らない
- `env.SSL_CERT_FILE` → `managed_config.toml`の`shell_environment_policy.set`。Goのモジュール取得をsandbox内で通すための設定で、理由と注意点は`docs/claude-settings.md`を参照
- `permissions.deny`/`ask`のBash → requirementsの`[rules] prefix_rules`（`forbidden`/`prompt`）。requirementsのrulesは`allow`を書けない
- `chmod`はClaudeでもCodexでも確認（`ask`/`prompt`）にしている。denyだと作業が止まってユーザーに戻されるため
- `docker`のaskは、Claudeではサブコマンドの列挙（書き込み・実行系）にしている。Claudeの権限は「deny→ask→allow」の順に評価され具体性は関係ないため、`Bash(docker*)`のような広いaskは`docker ps`等のallowを打ち消してしまう。Codexのpromptも同じサブコマンドを列挙している
- `permissions.allow`のBash（`git commit`・`gh`の参照系など）は対応するルールを置いていない。Codexのsandbox内のコマンドは、もともと確認なしで実行される

Claudeに揃えられない点（意図的な差分）:

- `sandbox.excludedCommands`（`gh *`・`docker *`・`hunk session *`・`./gradlew test *`・`go test *`・`APP_ENV=test go test *`・`rex *`）: Codexにはコマンド単位でsandbox外へ出す仕組みがないため、これらはCodexでは使えない（`go test`は動くが、`httptest.NewServer`のようにlocalhostで待ち受けるテストは失敗しうる）
- `defaultMode: auto`: `approvals_reviewer = "auto_review"`はmanaged側に置くと`-c`で上書きできず、デッドロックしたときに抜けられないため設定していない（既定の`user`）。使うなら`~/.codex/config.toml`に書く
- `git push`のforbiddenや`gh`・`docker`のpromptは前方一致なので、環境変数の前置（`GH_CONFIG_DIR=x gh ...`など）で迂回できる。Claudeの`Bash(git push*)`も同じ弱点を持ち、実質の防御はsandboxが担う
- `git commit --no-verify`・`gh auth`などのdeny: Claudeは`Bash(git commit*--no-verify*)`のように後ろに付いた形も止めるが、Codexのforbiddenは前方一致のため`git commit --no-verify`・`git commit -n`の直後形だけを止める
- `git rm`: Claudeは`-f`・`--force`が付いた形だけを`ask`にし、付かない形は`allow`にしている。Codexのルールは前方一致で、パスや`-r`の後ろに付く`-f`を判定できないため、`git rm`全体を`prompt`のままにしている
- `gh api`: Claudeは書き込みになりうるオプション（`-X`・`-f`など）が付いた形だけを`ask`にし、GETの形は分類器に任せている。Codexのルールは前方一致で、エンドポイントの後ろに付くオプションを判定できないため、`gh api`全体を`prompt`のままにしている
- `--dangerously-bypass-approvals-and-sandbox`などは、起動エラーにはならず、警告を出してrequirementsの値に戻される
- `permissions.allow`の`Edit(...)`（`~/workspaces/github.com/yyh-gl/dotfiles/design-principles-records/**`）: `design-principles`スキル（`claude/skills/design-principles/`）がClaude Code専用で、Codexからはこの保存先を読み書きしないため、Codex側に対応するルールは置いていない。`Edit(...)`のallowはsandboxの書き込み許可にも効くので、`sandbox.filesystem.allowWrite`には書いていない（書くとCodexの`requirements.toml`にも書き込み許可が必要になる）。読み込みはgrepで行い、蒸留は常にdotfilesの作業ディレクトリ内（プロジェクト内）で実行するため、`Read(...)`のallowは置いていない

受け入れているリスク:

- `~/Library/Caches/go-build`・`~/go/pkg/mod`をsandboxから書き込み可能にしている。GOCACHEのエントリはビルド時に再検証されず、改ざんされたオブジェクトがsandbox外のビルドにリンクされうる。キャッシュを共有しないとGoのビルドが毎回フルになるため受け入れている。Gradleは`init.d`・`init.gradle`・`gradle.properties`だけ書き込み禁止にしている
- `~/go/pkg/sumdb`もsandboxから書き込み可能にしている。置かれるのは署名付きの検証状態だけなので改ざんは署名の検証で分かるが、消されると、`sum.golang.org`が過去と矛盾する記録を返しても検知できなくなる
- `Edit(hooks/**)`はClaudeのEditツール経由だけをaskにしている。Bashからの書き込みは止めていない（dotfilesで作業する際に`hooks/`を編集できなくなるため）。Codexには対応するaskがない
- GitHubへのpushは、`.git-config/config`の`pushInsteadOf`でSSHに振り替えている。ghのトークンはキーチェーンにあり`hosts.yml`のdenyでは守れないため、HTTPS pushがcredential helper（`gh auth git-credential`）経由で通らないようにしている。fetchはHTTPSのままで、helperも使えるのでprivate repoも取れる（ClaudeもCodexも同じ）。設定を上書きする`git -c url...`・`GIT_CONFIG*`は、ClaudeもCodexも前方一致のdeny/forbiddenだけで、コマンドを判定するhookはどちらにもない
