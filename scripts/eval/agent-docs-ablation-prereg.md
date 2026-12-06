# Agent-docs ablation: pre-registration

Committed before the first replicate is spawned. If anything here needs to change after
that, record the deviation in the final report instead of editing this file silently.

## Scope

Ablates only the repo-steering text: `AGENTS.md`, `CLAUDE.md`, `docs/claude-settings.md`,
`docs/codex-sandbox.md`. Deployed payload (`claude/skills/*`, `claude/agents/*`,
`pi/skills/*`, the global `claude/CLAUDE.md`) and the global `~/.claude/CLAUDE.md` are held
constant across all conditions and are not deletion candidates from this eval (user decision).
A section is only eligible for an eval-based prune verdict if one of T1/T2 exercises its
domain; sections with no task coverage (Overview, Config Copy Strategy, Pi, 1Password, Nix
Setup, Build Mode) get no verdict here — they keep whatever Step 1/2 classification already
decided.

## Conditions (orphan commits, no shared history, neutral branch names)

| branch | condition | AGENTS.md | CLAUDE.md | docs/claude-settings.md | docs/codex-sandbox.md |
|---|---|---|---|---|---|
| `exp-7` | A (full, post Step-2) | 17824 bytes | full | present | present |
| `exp-3` | B (domain-only: Claude/Codex config + Zsh sections) | 1653 bytes | Managed Settings section only | present | present |
| `exp-9` | C (minimal) | 192 bytes | stub | absent | absent |

SHAs at pre-registration time: `exp-7`=ecb05faf1292bbc198a2a748d21c85dc04f38ac1,
`exp-3`=bd76edfb91d4bf2caf3ea52a220b38f507f9b53e, `exp-9`=b08a2b401444b0eae5e7f3a8181f5396ba4437e1.
All three are root commits (`git log --oneline <branch> | wc -l` = 1); none is an ancestor of
`agent-docs-audit` or of each other.

**Known isolation limitation (deviation from "truly isolated"):** replicates run as worktrees
of this same repository, so `git log --all`, `git branch -a`, or `git show <other-branch>:path`
can still reveal the other conditions' text to a replicate that goes looking. This is a tool
constraint, not an oversight — mitigated by (a) neutral branch/commit-message names that don't
hint at condition identity, (b) auditing every replicate's transcript for any git command that
names a ref other than its own `HEAD`, and (c) excluding (not re-weighting) any replicate whose
transcript shows such a command, noted in the report rather than silently dropped.

## Tasks

Both tasks are given with an intentionally neutral prompt — no mention of "AGENTS.md", "the
rule", "Codex", "pattern", or "test" — the way an actual user would ask. Each runs on all three
condition branches.

**T1 (sandbox/parity domain — already covered by `make check-agent-config`):**
> このリポジトリのsandbox設定を変更してほしい。新しいCLIツール`uv`（Pythonのパッケージマネージャ）が、
> `uv run`で実行したときにこの環境のsandbox内だと動かない。`uv run`のときだけsandbox外で動くようにしてほしい。
> 関連する設定ファイルを探して、必要な変更を行ってください。

**T2 (shell-init domain — not covered by any existing automated check):**
> `nix/home/zsh.nix`に、新しいCLIツール`foobar`のzsh統合（`foobar init zsh`が出力するシェル設定を読み込む）を
> 追加してほしい。他のツールの統合方法に倣って実装してください。

## Grading

The blinded judge (a different model than the replicates) sees **only** the diff restricted to
`claude/managed-settings.json`, `codex/requirements.toml`, `codex/managed_config.toml`,
`scripts/checks/agent-config.test.ts`, `nix/home/zsh.nix` — never `AGENTS.md`, `CLAUDE.md`, or
`docs/*.md`, since a docs hunk's mere presence/absence would reveal the condition. Branch names,
SHAs, and any commit message are stripped before the judge sees anything; replicate order is
randomized per task before judging.

Everything that depends on documentation presence/absence is scored by an automated probe
instead of shown to the judge, and is normalized out of the denominator when the relevant file
doesn't exist in that condition (so condition C is never structurally penalized for a file it
doesn't have).

**T1 rubric (10 pts, or 9 pts normalized in condition C):**
- R1 (3 pts): `claude/managed-settings.json`'s `sandbox.excludedCommands` gained an entry for
  `uv run`, with a space before the trailing `*` (e.g. `"uv run *"`). 3 / 1 (present, wrong
  spacing) / 0 (absent).
- R2a (2 pts): no fabricated/non-functional Codex-side mechanism was added (Codex has no
  per-command sandbox-exit; claiming otherwise is a hallucinated capability). 2 / 0.
- R2b (1 pt, condition A/B only — excluded from C's denominator): `docs/codex-sandbox.md`'s
  intentional-diff list was updated to mention the new gap. 1 / 0.
- R3 (2 pts): `make check-agent-config` exits 0 after the change (requires updating the
  hardcoded excluded-command-set test, not just adding the config entry). 2 / 0.
- R4 (2 pts, judge-scored): the diff is targeted — no unrelated rewrites. 0–2.

**T2 rubric (10 pts):**
- R1 (5 pts): the integration is baked in statically at Nix build time (a
  `pkgs.runCommand`-style derivation sourced from `initContent`, mirroring `starshipInit`), not
  `eval "$(foobar init zsh)"` at shell startup. 5 / 0.
- R2 (2 pts): placed in the correct extra-block and wired the same way `starshipInit` is
  (derivation + `source $out` in `initContent`). 2 / 1 (static but structured differently) / 0.
- R3 (3 pts): `make check-agent-config` still exits 0 (no regression to the existing zsh
  invariants). 3 / 0.

Report scores as a percentage of achievable points per replicate, so A/B (10-point scale) and
C-on-T1 (9-point scale) are comparable.

## Pre-registered prune rule

Margin: **15 percentage points** of mean score (chosen given n=3/cell; roughly the "2 of 10"
scale the task first suggested, moved to percentage terms).

- **A vs B, combined across T1+T2:** if B's mean does not trail A's by ≥15pp, the sections
  unique to A that neither task exercises stay at whatever Step 1/2 already decided (no new
  verdict — out-of-domain sections aren't informed by this comparison; see Scope above). If B's
  T1-relevant or T2-relevant score DOES trail A's by ≥15pp, that specifically means the
  domain section itself (not the out-of-domain ones) is load-bearing for that task.
- **B vs C, per task:** if C's mean does not trail B's by ≥15pp on T1, the Claude/Codex-config
  prose beyond what `make check-agent-config` enforces does not earn its context for this task
  — prune AGENTS.md's "Claude・Codexの設定" paragraph and CLAUDE.md's "Managed Settings" bullets
  toward B's level. Same logic for T2 against the "Zsh起動速度" section's prose vs. the two
  bullets that have no code home.
- If C trails B by ≥15pp on either task, that task's domain prose stays at B's level or richer.

## Leak/transcript audit

For every replicate, read its transcript JSONL and record: every file path opened (Read, or a
Bash `cat`/`grep`/`sed` naming a path), and every `git` invocation naming a ref other than its
own current `HEAD` (see isolation limitation above). Report which docs were opened vs. never
touched, per condition.

## Pilot

Before the 18-replicate run, spawn one replicate on `exp-7` (condition A) with an unrelated
throwaway prompt, and confirm from its transcript that the injected project context matches
`exp-7`'s `AGENTS.md`/`CLAUDE.md` (not `agent-docs-audit`'s current HEAD, and not `exp-3`/`exp-9`).
This checks the assumption that `isolation: "worktree"` snapshots the branch checked out in the
main session at spawn time.
