.DEFAULT_GOAL := help
NIX := /nix/var/nix/profiles/default/bin/nix

.PHONY: help
help: # Show this help
	@grep -hE '^[a-zA-Z0-9_-]+:.*# ' $(MAKEFILE_LIST) | awk -F':.*# ' '{printf "  %-16s %s\n", $$1, $$2}'

# 初回セットアップ。事前にXcode Command Line Toolsを入れ、リポジトリをHTTPSでcloneしておくこと（README参照）
.PHONY: init-hobby
init-hobby: # First-time setup: installs Homebrew, 1Password, Nix, then runs the first nix-darwin switch (hobby mode)
	$(MAKE) _init MODE=hobby

.PHONY: init-work
init-work: # First-time setup: installs Homebrew, Nix, then runs the first nix-darwin switch (work mode)
	$(MAKE) _init MODE=work

.PHONY: _init
_init:
	./bin/init.sh
	./bin/install-nix.sh
	@# nix-darwinは管理対象の/etc/zshrc・/etc/bashrcが既にあるとactivationを中断するため退避する
	@for f in zshrc bashrc; do \
	  if [ -e /etc/$$f ] && [ ! -L /etc/$$f ]; then sudo mv /etc/$$f /etc/$$f.before-nix-darwin; fi; \
	done
	@# makeのシェルにはインストール直後のNixのPATHが通っていないため、フルパスで呼ぶ
	sudo $(NIX) --extra-experimental-features 'nix-command flakes' run nix-darwin -- switch --flake .#yyh-gl-mac-$(MODE)

.PHONY: setup-hooks
setup-hooks: # Set up local git hooks for this repo
	git config core.hooksPath hooks

.PHONY: build-hobby
build-hobby: setup-hooks # Apply Nix then print the remaining manual steps (hobby mode)
	$(MAKE) nix-apply-hobby
	./bin/manual.sh

.PHONY: build-work
build-work: setup-hooks # Apply Nix then print the remaining manual steps (work mode)
	$(MAKE) nix-apply-work
	./bin/manual.sh

.PHONY: check-nix-tracked
check-nix-tracked:
	@# flake.nixはdotfiles=self（リポジトリ全体）をnix/home/claude.nix等へ渡すため、nix/配下に限らずリポジトリ全体が対象
	@untracked="$$(git ls-files --others --exclude-standard)"; \
	if [ -n "$$untracked" ]; then \
	  echo "error: untracked files (flakes won't see them until \`git add\`):"; \
	  echo "$$untracked"; \
	  exit 1; \
	fi

.PHONY: nix-apply-hobby
nix-apply-hobby: check-nix-tracked # Apply Nix configuration (hobby mode)
	sudo darwin-rebuild switch --flake .#yyh-gl-mac-hobby
	@# 1Password CLIのdesktop app統合（biometric認可）はsudo経由では動かないため、sudoを外して実行する
	./bin/import-secrets.sh
	./bin/install-kiritoru.sh

.PHONY: nix-apply-work
nix-apply-work: check-nix-tracked # Apply Nix configuration (work mode)
	sudo darwin-rebuild switch --flake .#yyh-gl-mac-work
	./bin/install-kiritoru.sh

.PHONY: nix-update
nix-update: # Update tools on Nix
	nix flake update

.PHONY: brew-upgrade
brew-upgrade: # Update Homebrew and upgrade formulae and casks
	brew update
	brew upgrade

.PHONY: nix-cleanup
nix-cleanup: # Cleanup Nix (keep generations from the last 14 days for rollback)
	sudo nix-collect-garbage --delete-older-than 14d

.PHONY: gitleaks-all
gitleaks-all: # Scan git history for secrets
	gitleaks git -v --redact

.PHONY: gitleaks-staged
gitleaks-staged: # Scan staged changes for secrets
	gitleaks git -v --redact --staged

.PHONY: test-mods
test-mods: # Test and validate Claude Code mods
	bun test claude/mods/prompt-highlight-md/hooks/lib
	@for mod in claude/mods/*/; do \
	  echo "== $$mod"; \
	  claude plugin validate $$mod || exit 1; \
	  if ls $$mod/hooks/*.test.ts >/dev/null 2>&1; then claude plugin test $$mod || exit 1; fi; \
	done

.PHONY: test-pi
test-pi: # Test Pi extensions
	bun test pi/extensions

.PHONY: check-agent-config
check-agent-config: # Verify Claude/Codex sandbox config parity and other agent-doc invariants
	bun test scripts/checks/agent-config.test.ts
