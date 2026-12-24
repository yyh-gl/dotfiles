{ mode, lib, pkgs, config, ... }:
let
  # starship init zshの出力をビルド時に生成する（起動のたびに実行するとfork分だけ遅くなる）。
  # 次の2点だけ置き換える。
  # - RPROMPT: right_formatを使っていないのに、毎プロンプトstarshipが起動されるのを避ける
  # - PROMPT2: `starship prompt --continuation`の出力（デフォルト値）を静的にする
  starshipInit = pkgs.runCommand "starship-init.zsh" { nativeBuildInputs = [ pkgs.starship ]; } ''
    export HOME=$TMPDIR
    starship init zsh --print-full-init | grep -v -e '^RPROMPT=' -e '^PROMPT2=' > $out
    cat >> $out <<'EOF'
    RPROMPT=""
    PROMPT2=$'%{\e[90m%}∙%{\e[0m%} '
    EOF
  '';
in {
  programs.zsh = {
    enable = true;

    setOptions = [ "CORRECT" ];

    # compinitはここで1回だけ実行する（nix-darwin側は無効化済み）。
    # -Cはcompauditと.zcompdumpの鮮度チェックを省略するため、下のactivationでapplyのたびにdumpを削除している。
    completionInit = "autoload -U compinit && compinit -C";

    envExtra = ''
      if [[ "$SHLVL" -eq 1 && ! -o LOGIN && -s "''${ZDOTDIR:-$HOME}/.zprofile" ]]; then
        source "''${ZDOTDIR:-$HOME}/.zprofile"
      fi
    '';

    profileExtra = ''
      if [[ "$OSTYPE" == darwin* ]]; then
        export BROWSER='open'
      fi

      export PAGER='less'

      typeset -gU cdpath fpath mailpath path

      export LESS='-F -g -i -M -R -S -w -X -z-4'

      if (( $#commands[(i)lesspipe(|.sh)] )); then
        export LESSOPEN="| /usr/bin/env $commands[(i)lesspipe(|.sh)] %s 2>&-"
      fi

      if [[ ! -d "$TMPDIR" ]]; then
        export TMPDIR="/tmp/$LOGNAME"
        mkdir -p -m 700 "$TMPDIR"
      fi
      TMPPREFIX="''${TMPDIR%/}/zsh"

      # `brew shellenv`の出力を静的に書いたもの（evalするとbrewの起動分だけ遅くなる）。
      # fpathの追加とexport FPATHは必須。.zprofileより後のcompinitが補完を拾うのと、
      # .zprofileを読まないネストしたシェルにFPATH経由で引き継ぐため。
      export HOMEBREW_PREFIX="/opt/homebrew"
      export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
      export HOMEBREW_REPOSITORY="/opt/homebrew"
      fpath[1,0]="/opt/homebrew/share/zsh/site-functions"
      export FPATH
      export PATH="/opt/homebrew/bin:/opt/homebrew/sbin''${PATH+:$PATH}"
      [ -z "''${MANPATH-}" ] || { export MANPATH="''${MANPATH%"''${MANPATH##*[!:]}"}"; export MANPATH=":''${MANPATH#"''${MANPATH%%[!:]*}"}"; }
      export INFOPATH="/opt/homebrew/share/info:''${INFOPATH:-}"
    '';

    initContent = ''
      # Prompt
      source ${starshipInit}

      # PATH
      # `defaults read`を毎回実行すると起動が遅くなるため、動的に読まず固定する
      export LANG=ja_JP.UTF-8
      export EDITOR=emacs VISUAL=emacs

      export PATH=$PATH:$HOME/go/bin
      export PATH="/opt/homebrew/bin:$PATH"
      export PATH="$HOME/.local/bin:$PATH"
      if [ -n "''${REX_BIN_DIR:-}" ]; then
          export PATH="$REX_BIN_DIR:$PATH"
      fi
      typeset -U path cdpath fpath manpath

      # Environment variables
      ${lib.optionalString (mode == "hobby") ''
      # sandbox内から書き換えられても任意コードが動かないよう、sourceせずKEY=VALUEの行だけを読む
      local _dotenv="$HOME/workspaces/github.com/yyh-gl/dotfiles/.env" _k _v
      if [[ -r "$_dotenv" ]]; then
        while IFS='=' read -r _k _v || [[ -n "$_k" ]]; do
          _k=''${_k#export }
          [[ "$_k" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]] || continue
          _v=''${_v#\"}; _v=''${_v%\"}; _v=''${_v#\'}; _v=''${_v%\'}
          export "$_k=$_v"
        done < "$_dotenv"
      fi
      ''}

      # このリポジトリに載せたくない機械固有の設定（個人的なパスのエイリアスなど）
      [[ -r "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

      # Completion
      zmodload zsh/complist
      zstyle ':completion:*' menu select
      zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

      # cd → ls
      cdls() { \cd "$@" && ls -GF }

      # Git
      # `git push -f`を--force-with-leaseに置き換える（gitのaliasでは組み込みコマンドを上書きできないため関数にする）。
      # 置き換えるのは短縮形の-fだけ。leaseなしで強制pushしたいときは--forceと書く
      git() {
        local -a args
        local arg flags seen_push
        while (( $# )); do
          arg=$1; shift
          if [[ -z "$seen_push" ]]; then
            args+=("$arg")
            case "$arg" in
              push) seen_push=1 ;;
              # 値を次の引数に取るグローバルオプション
              -C|-c|--git-dir|--work-tree|--namespace|--config-env|--attr-source)
                (( $# )) && { args+=("$1"); shift } ;;
              -*) ;;
              *) break ;;
            esac
            continue
          fi
          case "$arg" in
            --) args+=("$arg"); break ;;
            --*) args+=("$arg") ;;
            -?*)
              # -fuのようにまとめた指定にも対応する。-o以降は--push-optionの値なので触らない
              flags=''${arg%%o*}
              if [[ "$flags" == *f* ]]; then
                args+=(--force-with-lease)
                arg="''${flags//f/}''${arg#"$flags"}"
              fi
              [[ "$arg" != - ]] && args+=("$arg")
              [[ "$arg" == *o && "$arg" != *o*o ]] && (( $# )) && { args+=("$1"); shift } ;;
            *) args+=("$arg") ;;
          esac
        done
        command git "''${args[@]}" "$@"
      }

      gico() {
        local branch
        branch=$(git branch --format='%(refname:short) %(contents:subject)' | fzf +m | awk '{print $1}')
        [[ -n "$branch" ]] && git checkout "$branch"
      }

      # 作業ツリーに変更があるファイル（未ステージ・未追跡）をfzfで選んでaddする。ctrl-dでdiffを見る
      giad() {
        local input key
        local -a addfiles
        while input=$({ git -c core.quotepath=false diff --name-only --relative; git -c core.quotepath=false ls-files --others --exclude-standard; } |
            sort -u |
            fzf --multi --exit-0 --expect=ctrl-d); do
          key=$(head -1 <<< "$input")
          addfiles=("''${(@f)$(tail -n +2 <<< "$input")}")
          [[ -z "''${addfiles[*]}" ]] && continue
          if [ "$key" = ctrl-d ]; then
            git diff --color=always -- "''${addfiles[@]}" | less -R
          else
            git add -- "''${addfiles[@]}"
          fi
        done
      }

      gla() {
        if [[ -n "$(git status --porcelain)" ]]; then
          echo "uncommitted changes exist; commit or stash them first" >&2
          return 1
        fi
        local default_branch dest_branch
        # origin/HEADはcloneのときに設定済み。ネットワークに出ない
        default_branch=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
        default_branch=''${default_branch#origin/}
        [[ -z "$default_branch" ]] && default_branch=$(git remote show origin | awk '/HEAD branch/ {print $NF}')
        dest_branch="''${1:-$default_branch}"
        git switch "$default_branch"
        git fetch origin
        git reset --hard "origin/$default_branch"
        gh poi
        git switch "$dest_branch"
      }

      rom() {
        git add .
        git cm -m "tmp"
      }

      back() {
        git reset HEAD~
      }

      # Piはホストに直接インストールせず、常にDocker Sandbox内のpiを使う。
      # sandboxは明示的に`sbx rm`するまで永続するので、ディレクトリごとに初回だけ`sbx run`で作成・ログインし、
      # 以降は`sbx exec`で中のpiコマンドを呼ぶ（認証情報の設定はbin/manual.sh参照）。
      # OpenRouter経由で使うため、pi/sbx-mixins/openrouter（OpenRouter固有の認証設定）と
      # pi/sbx-mixins/base（OpenRouterと無関係な汎用設定）をmixinとして重ね、
      # デフォルトモデルを常に付与する（別モデルを使いたいときは起動後に/modelで切り替える）。
      # sbxはsandbox作成時のカレントディレクトリをその作業領域として固定マウントし、
      # 別ディレクトリから`sbx run --name`で同名に再アタッチしても最初のマウントのまま動く。
      # そのため名前を"pi"に固定せず、カレントディレクトリから算出したサンドボックス名を使う
      # （ディレクトリごとに別コンテナ・別マウントになる）。
      # 初回の`sbx run`にも`--`以降で`--model`を渡し、Piの起動時プロバイダ自動解決に入らせない
      # （`--model`無しで起動すると、Piがプロバイダ自動解決に入りAnthropicのログインを求めてくることがある。
      # `sbx run [flags] [AGENT|SANDBOX_KIT] [PATH...] [-- AGENT_ARGS...]`という構文で、
      # `--`以降の引数はpiにそのまま渡る）。
      # Nixの複数行文字列中で波括弧付きの変数展開（$の直後に波括弧）を書くとNix側の展開として
      # 解釈されてしまうため、ここでは波括弧を使わず`-`で変数名の終端を示す形にしている
      pi() {
        local defaultModel="openrouter/~openai/gpt-sol-latest"
        local dirHash=$(echo -n "$PWD" | md5 -q | cut -c1-8)
        local dirBase=$(basename "$PWD")
        local dirName=$(printf '%s' "$dirBase" | tr -c 'a-zA-Z0-9_.-' '-')
        local sbxName="pi-$dirName-$dirHash"
        if sbx ls 2>/dev/null | awk 'NR>1 {print $1}' | grep -qx "$sbxName"; then
          # -it無しだとTTYが割り当てられず、TUIであるpiが応答待ちで固まる
          sbx exec -it "$sbxName" -- pi --model "$defaultModel" "$@"
        else
          echo "pi sandbox not found for this directory; creating it as '$sbxName' (first run only)..." >&2
          # pi-kitはホームを/home/agentに固定した独立コンテナで、ホストの~/.pi/agent
          # （pi.nixがskills・extensionsをsymlinkする先）はマウントされないため中から見えない。
          # ~/.pi/agent/配下のsymlinkはNix storeを指しておりコンテナ内では解決できないので、
          # マウント元はリポジトリのpi/skills・pi/extensionsを直接使う（追加workspaceは
          # サンドボックス作成時にのみ固定され、以降は`sbx exec`で引き継がれる）。
          sbx run --name "$sbxName" \
            --kit "$HOME/workspaces/github.com/yyh-gl/dotfiles/pi/sbx-mixins/base" \
            --kit "$HOME/workspaces/github.com/yyh-gl/dotfiles/pi/sbx-mixins/openrouter" \
            docker.io/sbx/pi-kit:latest \
            "$PWD" \
            "$HOME/workspaces/github.com/yyh-gl/dotfiles/pi/skills:/home/agent/.pi/agent/skills:ro" \
            "$HOME/workspaces/github.com/yyh-gl/dotfiles/pi/extensions:/home/agent/.pi/agent/extensions:ro" \
            -- --model "$defaultModel" "$@"
        fi
      }

    '';

    loginExtra = ''
      {
        zcompdump="''${ZDOTDIR:-$HOME}/.zcompdump"
        if [[ -s "$zcompdump" && (! -s "''${zcompdump}.zwc" || "$zcompdump" -nt "''${zcompdump}.zwc") ]]; then
          zcompile "$zcompdump"
        fi
      } &!

      # IDEやツールが`zsh -l -c`で起動した非対話のlogin shellには、バナーも外部コマンドの実行も不要
      if [[ -o interactive ]]; then
        if (( $+commands[fortune] )); then
          if [[ -t 0 || -t 1 ]]; then
            fortune -s
            print
          fi
        fi

        echo "\n<< Used IP address >>"
        echo -n " -> "
        # en0固定だと有線LANやUSBアダプタ接続時に取れないため、デフォルトルートのインターフェースを使う
        _default_if=$(route -n get default 2>/dev/null | awk '/interface:/ {print $2}')
        ipconfig getifaddr "''${_default_if:-en0}" || echo "No Connection"
        unset _default_if

        echo "\n<< Machine Used >>"
        df -h .

        echo "\n<< Uptime >>"
        echo -n " -> "
        uptime

        source "$HOME/.local/bin/celebrate-anniversary.sh"

        echo
        figlet -f banner3-D -w 300 Welcome
      fi
    '';

    logoutExtra = ''
      cat <<-'EOF'

      Thank you. Come again!
        -- Dr. Apu Nahasapeemapetilon
      EOF
    '';

    shellAliases = {
      cd = "cdls";
      fix = "e $HOME/workspaces/github.com/yyh-gl/dotfiles/nix/home/zsh.nix";
      load = "exec $SHELL -l";
      ls = "ls -GF";
      ll = "ls -lGF";
      la = "ls -alGF";
      e = "emacs";
      fixe = "e $HOME/workspaces/github.com/yyh-gl/dotfiles/.emacs.d/init.el";
      xcode = "open -a Xcode";
      k = "kubectl";
      kc = "kubectx";
      kn = "kubens";
      dsh = ''docker exec -it $(docker ps | fzf --header-lines=1 | cut -f 1 -d " ") /bin/bash'';
      ksh = ''kubectl exec -it $(kubectl get po | fzf --header-lines=1 | cut -f 1 -d " ") -- /bin/bash'';
      dot = "cd $HOME/workspaces/github.com/yyh-gl/dotfiles";
      my = "cd $HOME/workspaces/github.com/yyh-gl/my-agent-teams";
      hd = "hunk diff";
    } // (lib.optionalAttrs (mode == "hobby") {
      supabase = "npx supabase";
      sb = "supabase";
      tailscale = "/Applications/Tailscale.app/Contents/MacOS/Tailscale";
      ts = "tailscale";
      tf = "terraform";
      play = "cd $HOME/workspaces/github.com/yyh-gl/go-playground/";
      anti = "cd $HOME/workspaces/github.com/Anti-Pattern-Inc/";
      blog = "cd $HOME/workspaces/github.com/yyh-gl/tech-blog/";
      api = "cd $HOME/workspaces/github.com/yyh-gl/hobigon-golang-api-server/";
      ur = "cd $HOME/workspaces/github.com/yyh-gl/urLogs";
      hobigon = "cd $HOME/workspaces/github.com/yyh-gl/hobigon/";
      br = ''cd "$HOME/Library/Mobile Documents/iCloud~md~obsidian/Documents/main"'';
      sl = "cd $HOME/workspaces/github.com/yyh-gl/slide-decks/";
      kf = "cd $HOME/workspaces/github.com/yyh-gl/slide-decks/slides/261114_kotlin-fest_lincheck/";
      ant = "cd $HOME/workspaces/github.com/yyh-gl/assist-ant/";
    }) // (lib.optionalAttrs (mode == "work") {
      # Add aliases for work
    });
  };

  # compinit -Cは補完の追加を自動検知しないので、applyのたびに.zcompdumpを捨てて次の起動で作り直させる
  home.activation.resetZcompdump = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    rm -f "${config.home.homeDirectory}/.zcompdump" "${config.home.homeDirectory}/.zcompdump.zwc"
  '';
}
