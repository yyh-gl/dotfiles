// AGENTS.md/CLAUDE.mdの文章で説明していたルールを実行可能なチェックに変換したもの。
// 対応する文章は該当ファイルから削除・縮約している。一致しなくなったら文章を直すのではなくここを直す。
import { describe, expect, test } from "bun:test";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";

import claudeSettings from "../../claude/managed-settings.json";
import codexManagedConfig from "../../codex/managed_config.toml";
import codexRequirements from "../../codex/requirements.toml";

const ROOT = join(import.meta.dir, "..", "..");
const read = (path: string) => readFileSync(join(ROOT, path), "utf8");

describe("claude/managed-settings.json: sandbox.excludedCommands", () => {
  const excluded: string[] = claudeSettings.sandbox.excludedCommands;

  // 公式ドキュメントの記法。スペースがないと一致しない（AGENTS.md/CLAUDE.md「sandbox下でのコマンドの書き方」参照）
  test("every wildcard entry has a space before the trailing *", () => {
    for (const pattern of excluded) {
      if (pattern.endsWith("*")) {
        expect(pattern.endsWith(" *")).toBe(true);
      }
    }
  });

  // どのコマンドを除外しているかの現状を固定する。変更したらCLAUDE.mdの該当理由も見直すこと
  test("matches the documented set of excluded command prefixes", () => {
    expect(new Set(excluded)).toEqual(
      new Set([
        "gh *",
        "docker *",
        "hunk session *",
        "./gradlew test *",
        "go test *",
        "APP_ENV=test go test *",
        "rex *",
      ]),
    );
  });
});

describe("claude/managed-settings.json ⇄ codex/*.toml parity (docs/codex-sandbox.md)", () => {
  type CredFile = { path: string; mode: string };
  const claudeCredPaths = (claudeSettings.sandbox.credentials.files as CredFile[])
    .filter((f) => f.mode === "deny")
    .map((f) => f.path);
  const claudeDenyReadGlobs = (claudeSettings.permissions.deny as string[])
    .map((p) => p.match(/^Read\((.+)\)$/)?.[1])
    .filter((p): p is string => !!p && p.startsWith("**/"));
  const codexDenyRead: string[] = codexRequirements.permissions.filesystem.deny_read;

  test("credential file paths are all denied for read in codex requirements.toml", () => {
    for (const path of claudeCredPaths) {
      expect(codexDenyRead).toContain(path);
    }
  });

  test("glob-style deny-read patterns (.env/secrets/credentials/*.pem/*.key) match in form", () => {
    for (const glob of claudeDenyReadGlobs) {
      const codexForm = "/**/" + glob.slice("**/".length);
      expect(codexDenyRead).toContain(codexForm);
    }
  });

  test("allowed network domains are identical", () => {
    const claudeDomains = new Set(claudeSettings.sandbox.network.allowedDomains);
    const codexDomains = new Set(
      Object.entries(codexRequirements.experimental_network.domains)
        .filter(([, v]) => v === "allow")
        .map(([domain]) => domain),
    );
    expect(codexDomains).toEqual(claudeDomains);
  });

  test("writable filesystem paths match, except ~/.claude/logs which is Claude-only", () => {
    const claudeWrite = new Set(
      (claudeSettings.sandbox.filesystem.allowWrite as string[]).filter(
        (p) => p !== "~/.claude/logs",
      ),
    );
    const codexWrite = new Set(
      Object.entries(codexRequirements.permissions.dotfiles.filesystem)
        .filter(([, v]) => v === "write")
        .map(([path]) => path),
    );
    expect(codexWrite).toEqual(claudeWrite);
  });

  // go mod tidyなどはモジュールキャッシュとは別に、GOPATH/pkg/sumdbへチェックサムDBの検証状態を書く
  test("Go's module cache and checksum database state are both writable", () => {
    const claudeWrite = claudeSettings.sandbox.filesystem.allowWrite as string[];
    expect(claudeWrite).toContain("~/go/pkg/mod");
    expect(claudeWrite).toContain("~/go/pkg/sumdb");
  });

  // sandbox内ではtrustdを使えず、これがないとGoのモジュール取得がTLS検証で失敗する（docs/claude-settings.md）
  test("SSL_CERT_FILE points to the macOS CA bundle in both", () => {
    const bundle = "/etc/ssl/cert.pem";
    expect(claudeSettings.env).toHaveProperty("SSL_CERT_FILE", bundle);
    expect(codexManagedConfig.shell_environment_policy).toHaveProperty("set.SSL_CERT_FILE", bundle);
  });

  test("denied credential-reading environment variables are identical", () => {
    type EnvVar = { name: string; mode: string };
    const claudeEnvVars = new Set(
      (claudeSettings.sandbox.credentials.envVars as EnvVar[])
        .filter((v) => v.mode === "deny")
        .map((v) => v.name),
    );
    const codexEnvVars = new Set(
      codexManagedConfig.shell_environment_policy.exclude as string[],
    );
    expect(codexEnvVars).toEqual(claudeEnvVars);
    // KEY・SECRET・TOKENを含む変数も除外対象にするための前提。AGENTS.mdの注記を参照
    expect(codexManagedConfig.shell_environment_policy.ignore_default_excludes).toBe(false);
  });

  type PrefixRule = { pattern: { token: string }[]; decision: string };
  const prefixRules: PrefixRule[] = codexRequirements.rules.prefix_rules;
  const codexPromptPrefixes = (head: string) =>
    new Set(
      prefixRules
        .filter((r) => r.decision === "prompt" && r.pattern[0]?.token === head)
        .map((r) => r.pattern.map((t) => t.token).join(" ")),
    );

  test("docker subcommands that require Claude's `ask` also require Codex's `prompt`", () => {
    const claudeDockerAsk = new Set(
      (claudeSettings.permissions.ask as string[])
        .map((p) => p.match(/^Bash\(docker ([\w-]+)(?: \*)?\)$/)?.[1])
        .filter((sub): sub is string => !!sub && sub !== "-* *" && sub !== "compose"),
    );
    const claudeDockerComposeAsk = new Set(
      (claudeSettings.permissions.ask as string[])
        .map((p) => p.match(/^Bash\(docker compose ([\w-]+) \*\)$/)?.[1])
        .filter((sub): sub is string => !!sub),
    );
    const codexDocker = new Set(
      [...codexPromptPrefixes("docker")].map((p) => p.replace(/^docker /, "")),
    );
    for (const sub of claudeDockerAsk) expect(codexDocker).toContain(sub);
    for (const sub of claudeDockerComposeAsk) expect(codexDocker).toContain(`compose ${sub}`);
  });

  test("non-docker gh/git/chmod subcommands needing `ask` also need Codex's `prompt`", () => {
    const claudeAsk = (claudeSettings.permissions.ask as string[]).filter(
      (p) => !p.startsWith("Bash(docker") && p !== "Edit(hooks/**)",
    );
    for (const pattern of claudeAsk) {
      const tokens = pattern.match(/^Bash\(([^)]+)\)$/)?.[1]?.replace(/\*/g, "").trim();
      expect(tokens).toBeDefined();
      const head = tokens!.split(/\s+/)[0];
      const matched = [...codexPromptPrefixes(head)].some((rule) => tokens!.startsWith(rule));
      expect(matched).toBe(true);
    }
  });
});

describe("design-principlesスキル: 記録の保存先", () => {
  const RECORDS_DIR = "design-principles-records";
  const STORE = `~/workspaces/github.com/yyh-gl/dotfiles/${RECORDS_DIR}`;
  const git = (...args: string[]) => Bun.spawnSync(["git", ...args], { cwd: ROOT });

  // ponder・dev-teamは他リポジトリから新しい記録をWriteツールで書く。Edit(...)のallowはWriteツールにも効き、
  // sandboxの書き込み許可も広げる（別リポジトリでは"."がこのパスを含まないため必須）
  test("Edit on the store is pre-approved", () => {
    const allow = claudeSettings.permissions.allow as string[];
    expect(allow).toContain(`Edit(${STORE}/**)`);
  });

  // 記録をReadツールで読むのは蒸留（design-principles/SKILL.md）だけで、必ずdotfilesの作業ディレクトリ内
  // （プロジェクト内）で実行する。プロジェクト内のReadに明示ルールは要らない（既存のallowにも例がない）
  test("Read on the store has no separate allow rule (reads happen inside this project)", () => {
    const allow = claudeSettings.permissions.allow as string[];
    expect(allow).not.toContain(`Read(${STORE}/**)`);
  });

  // 記録には他プロジェクトの設計の背景が入る。このリポジトリはPUBLICなので、コミットさせない
  test("records are ignored by the repo's own .gitignore and none is tracked", () => {
    const ignored = git("check-ignore", "-v", `${RECORDS_DIR}/example.md`);
    expect(ignored.stdout.toString()).toStartWith(".gitignore:");
    expect(git("ls-files", RECORDS_DIR).stdout.toString()).toBe("");
  });

  const referencePath = "claude/skills/design-principles/references/apply-and-record.md";

  test("the shared reference file exists", () => {
    read(referencePath);
  });

  test("ponder and dev-team both reference it", () => {
    expect(read("claude/skills/ponder/SKILL.md")).toContain(referencePath);
    expect(read("claude/skills/dev-team/SKILL.md")).toContain(referencePath);
  });

  test("the skill and its reference file point to the store, and nothing points to the old one", () => {
    const skillDocs = [referencePath, "claude/skills/design-principles/SKILL.md"].map(read);
    for (const doc of skillDocs) expect(doc).toContain(STORE);

    const oldStore = "~/.local/share/design-principles";
    for (const text of [...skillDocs, JSON.stringify(claudeSettings)]) {
      expect(text).not.toContain(oldStore);
    }
  });
});

describe("claude/skills/principle-*: 蒸留した原則", () => {
  const leaves = readdirSync(join(ROOT, "claude/skills")).filter((d) => d.startsWith("principle-"));

  for (const dir of leaves) {
    const [, frontmatter = "", body = ""] =
      read(`claude/skills/${dir}/SKILL.md`).match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/) ?? [];
    const meta = Bun.YAML.parse(frontmatter) as Record<string, unknown>;

    // 付け忘れると、descriptionが全セッションのスキル一覧に載ってしまう
    test(`${dir}: is never offered for automatic invocation`, () => {
      expect(meta["disable-model-invocation"]).toBe(true);
    });

    test(`${dir}: name matches its directory`, () => {
      expect(meta.name).toBe(dir);
    });

    // ponder・dev-teamは`grep '^description:'`の1行だけを索引として読む
    test(`${dir}: the description line alone carries the whole description`, () => {
      const line = frontmatter.match(/^description:.*$/m)?.[0] ?? "";
      const fromLine = (Bun.YAML.parse(line) as Record<string, unknown> | null)?.description;
      expect(fromLine).toBeString();
      expect(fromLine).not.toBe("");
      expect(fromLine).toBe(meta.description);
    });

    // 根拠（記録のファイル名）はPUBLICリポジトリに出さない。適用はdescriptionと二重に書かない
    test(`${dir}: body states the reason and exceptions only`, () => {
      expect(body).toMatch(/^# .+$/m);
      expect(body).toMatch(/^- 理由: .+$/m);
      expect(body).toMatch(/^- 例外: .+$/m);
      expect(body).not.toMatch(/^- (根拠|適用):/m);
    });
  }
});

describe("CLAUDE_CODE_PLUGIN_DIRS ⇄ claude/mods/*", () => {
  test("every mod directory with a plugin.json is listed, and nothing extra is", () => {
    const listed = new Set(
      (claudeSettings.env.CLAUDE_CODE_PLUGIN_DIRS as string)
        .split(":")
        .map((p) => p.split("/").pop()!),
    );
    const actual = new Set(
      readdirSync(join(ROOT, "claude/mods"), { withFileTypes: true })
        .filter(
          (e) =>
            e.isDirectory() &&
            readdirSync(join(ROOT, "claude/mods", e.name)).includes(".claude-plugin"),
        )
        .map((e) => e.name),
    );
    expect(listed).toEqual(actual);
  });
});

describe("pi/sbx-mixins/*/spec.yaml", () => {
  const mixinDirs = readdirSync(join(ROOT, "pi/sbx-mixins"), { withFileTypes: true }).filter((e) =>
    e.isDirectory(),
  );

  for (const dir of mixinDirs) {
    test(`${dir.name}: schemaVersion is "2" and has a non-empty name`, async () => {
      const spec = (await import(`../../pi/sbx-mixins/${dir.name}/spec.yaml`)).default as {
        schemaVersion: string;
        name: string;
      };
      expect(spec.schemaVersion).toBe("2");
      expect(spec.name.length).toBeGreaterThan(0);
    });
  }
});

describe("bin/import-secrets.sh", () => {
  // commit署名専用鍵と同様、sandboxの**/*.key・**/*.pemのdenyとRead(**/*.key)に引っかかるため禁止
  test("no destination path uses a .key or .pem extension", () => {
    const script = read("bin/import-secrets.sh");
    expect(script).not.toMatch(/\.(key|pem)["'\s]/);
  });
});

describe("zsh startup performance invariants (AGENTS.md「Zsh起動速度」: 戻さないこと)", () => {
  const zshNix = read("nix/home/zsh.nix");
  const darwinDefault = read("nix/darwin/default.nix");

  test("compinit runs exactly once, with -C", () => {
    expect(zshNix).toMatch(/completionInit\s*=\s*"autoload -U compinit && compinit -C"/);
  });

  test("nix-darwin's own completion/prompt init is disabled to avoid double compinit", () => {
    expect(darwinDefault).toMatch(/enableGlobalCompInit\s*=\s*false/);
    expect(darwinDefault).toMatch(/enableBashCompletion\s*=\s*false/);
    expect(darwinDefault).toMatch(/promptInit\s*=\s*"";/);
  });

  test("brew shellenv is inlined statically, not eval'd at shell startup", () => {
    expect(zshNix).not.toMatch(/eval\s+"\$\(brew shellenv/);
  });

  test("starship init is baked in at build time, not eval'd at shell startup", () => {
    expect(zshNix).not.toMatch(/eval\s+"\$\(starship init zsh\)"/);
  });

  test("LANG is a static export, not read via `defaults` at shell startup", () => {
    expect(zshNix).toMatch(/export LANG=ja_JP\.UTF-8/);
    expect(zshNix).not.toMatch(/\$\(defaults read/);
  });
});

describe("scripts/celebrate-anniversary.sh (.zloginから毎回sourceされる: プロセス/サブシェルをforkしない)", () => {
  const script = read("scripts/celebrate-anniversary.sh");

  test("computes dates via zsh/datetime, not an external date process", () => {
    expect(script).toMatch(/zmodload zsh\/datetime/);
    expect(script).not.toMatch(/\/bin\/date|`date |\$\(date /);
  });
});

describe("root CLAUDE.md/AGENTS.md doc references resolve", () => {
  const referenced = new Set(
    [read("CLAUDE.md"), read("AGENTS.md")]
      .join("\n")
      .match(/docs\/[\w.-]+\.md/g) ?? [],
  );

  test("every referenced docs/*.md file (excluding docs/plans, which is gitignored) exists", () => {
    for (const path of referenced) {
      readFileSync(join(ROOT, path), "utf8");
    }
  });
});

// レビューHTMLの指摘カードに付ける「確認済み」トグル（GitHubのPRレビュー画面のViewed相当）。
// 同じCSS・JSを6つのテンプレートにコピーしているので、ずれないようにここで固定する
describe("review report templates: 確認済みトグル", () => {
  const templates = ["claude", "pi"].flatMap((agent) =>
    [
      "adversarial-verification/assets/template.html",
      "performance-review/assets/template.html",
      "dev-team/assets/review-report.html",
    ].map((path) => `${agent}/skills/${path}`),
  );
  const html = Object.fromEntries(templates.map((path) => [path, read(path)]));
  const script = (src: string) => src.match(/<script>([\s\S]*?)<\/script>/)?.[1].trim() ?? "";
  const toggleCss = (src: string) =>
    src.match(/\/\* ---- 確認済みトグル[\s\S]*?(?=\n {2}\/\* ----|\n<\/style>)/)?.[0] ?? "";

  test("every template carries the same non-empty script", () => {
    for (const path of templates) {
      expect(script(html[path])).not.toBe("");
      expect(script(html[path])).toBe(script(html[templates[0]]));
    }
  });

  test("every template carries the same non-empty toggle CSS block", () => {
    for (const path of templates) {
      expect(toggleCss(html[path])).not.toBe("");
      expect(toggleCss(html[path])).toBe(toggleCss(html[templates[0]]));
    }
  });

  test("every template has exactly one progress element", () => {
    for (const path of templates) {
      expect(html[path].match(/class="review-progress"/g)?.length).toBe(1);
    }
  });

  test("every finding heading ends with the 確認済み checkbox", () => {
    for (const path of templates) {
      const headings = [...html[path].matchAll(/<div class="finding">\s*<h3>(.*?)<\/h3>/g)].map((m) => m[1]);
      expect(headings.length).toBeGreaterThan(0);
      for (const heading of headings) {
        expect(heading).toMatch(
          /<label class="finding-viewed"><input type="checkbox" class="finding-check">確認済み<\/label>$/,
        );
      }
    }
  });

  // dev-teamは採否の質問でA1/P1/R1のIDを指定させるため、折り畳んでもIDと深刻度は見せる
  test("collapsing keeps the finding id and severity badge visible", () => {
    const css = toggleCss(html[templates[0]]);
    expect(css).not.toMatch(/is-checked[^{]*(\.finding-id|\.sev-badge)[^{]*\{[^}]*display:\s*none/);
  });
});
