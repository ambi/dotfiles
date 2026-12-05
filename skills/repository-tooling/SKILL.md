---
name: repository-tooling
description: Bootstrap a repository's developer toolchain or audit whether local development and CI can reproduce it from a fresh checkout. Covers dependency ownership, version locking, and verification tasks.
---

# Repository tooling

For a targeted tool or task change, trace the affected declaration to the
command or CI job that uses it. Verify the affected path and stop when the
requested outcome is confirmed. Use the full workflow below for repository
setup and toolchain reproducibility audits.

## Workflow

1. Read the repository instructions and inspect its manifests, lockfiles, mise
   configuration, task runner, scripts, CI, containers, source types, shebangs,
   and nested project roots.
2. Build a toolchain inventory using the ownership layers below. Account for
   every command required to install dependencies, generate code, format, lint,
   type-check, test, build, scan, and run CI. Record why each plausible tool is
   required or not applicable.
3. Give every required tool one authoritative declaration at the lowest layer
   that naturally owns its version. Preserve an established equivalent when it
   is reproducible; avoid declaring the same tool in mise and an ecosystem
   manifest without a concrete reason.
4. Follow the repository's version policy. If none exists, use exact versions
   or moving selectors backed by committed lockfiles. Keep monorepo tools at the
   narrowest shared root that owns all of their inputs.
5. Reuse the existing task runner. Keep focused lint, test, build, and generation
   tasks callable on their own and give consumers explicit setup prerequisites.
   Keep checks that leave tracked files unchanged separate from formatting and
   dependency updates. Use mise tasks when mise is adopted and the repository
   has no task runner.
6. Have local checks and existing CI call the same repository-owned tasks.
   If CI selects jobs by change impact, require every selected job to pass and
   run the full set when impact is unclear. Give costly checks that need a
   separate environment a dedicated entry point. Creating an otherwise absent
   CI system remains a separate decision.
7. Install tools and modify files only when setup is authorized. An audit or
   explanation reports missing declarations and wiring without changing them.
8. Follow the documented bootstrap, install, and aggregate check from a fresh
   checkout in an environment without the developer's global configuration or
   installed tools. A clean CI job or container can supply that environment.
   Report which steps ran and which remain unverified if the environment limits
   the check.

## Ownership layers

| Layer | What belongs here | Typical declaration |
| --- | --- | --- |
| Bootstrap | mise itself and anything required before `mise install` can run | OS package manifest, installer/bootstrap script, devcontainer, CI setup action, and concise setup documentation |
| Runtimes and package managers | Go, Bun, Node.js, Python, and other execution environments selected by the repository | Repository-local `mise.toml` |
| Ecosystem dependencies | Tools resolved and locked with application packages, especially tools imported by config or plugins | `devDependencies` plus the package lockfile, Go tool dependencies, or the ecosystem's equivalent |
| Standalone repository tools | External binaries used by repository checks but not naturally owned by its package graph | Repository-local `mise.toml` |
| Runtime-provided tools | Commands shipped by a declared runtime, such as `gofmt` and `go test` | The runtime version; add no duplicate tool declaration |
| Entry points | Stable install, check, format, lint, test, build, scan, and generation commands | Existing task runner, package scripts, or mise tasks |

mise cannot bootstrap itself. Verify that local setup and CI can obtain a
compatible mise release before relying on `mise.toml`; pin or constrain that
release wherever the bootstrap mechanism supports it. Project checks must still
declare their mise-managed tools locally even when a developer also installs
them in global mise configuration.

## mise lockfiles

When the repository uses `mise.lock`, use `mise lock --platform` with the
supported OS and CPU targets. Commit the lockfile and any dependency sidecars it
references. With a mise release that supports the lockfile format and flags,
check the same targets with `mise lock --check --platform` and install in CI with
`mise install --locked`. Keep package-manager installs locked as well. See the
[mise CI guide](https://mise.jdx.dev/continuous-integration.html).

## Selection cues

Treat these as cues, not a closed catalog. Inspect the actual project before
selecting tools.

- **Python:** Declare Python and uv in repository-local mise. Keep application
  and development dependencies in `pyproject.toml`, commit `uv.lock`, and use
  locked `uv run` invocations in checks. For a new project, use Ruff for linting
  and formatting, pytest for tests, and consider ty for type checking after
  confirming project compatibility. Preserve an established mypy or Pyright
  setup instead of running redundant type checkers. Keep Ruff, pytest, and ty in
  the project's development dependency group rather than also declaring them in
  mise.
- **Go:** Declare Go at a version compatible with `go.mod`, its `toolchain`
  directive, and CI. Use runtime-provided checks such as `gofmt`, `go vet`, and
  `go test`; consider repository-local golangci-lint for broader linting. Manage
  each external binary consistently through repository-local mise or Go's tool
  dependency mechanism, while Go modules remain in `go.mod` and `go.sum`.
- **JavaScript and TypeScript with Bun.** Pin Bun through the repository's
  toolchain and keep any `packageManager` declaration aligned. Commit the lockfile
  (`bun.lock` for current Bun) at each install root. Use `bun ci` or
  `bun install --frozen-lockfile` for repeatable installs. Reuse package scripts
  for checks and keep the type check explicit. Choose linting, formatting, and
  non-watch test commands based on the project's needs and supported Bun version.
  Bun's built-in commands, Biome, and Vitest are options. Declare additional tools
  such as Vite or Knip in `devDependencies` when the project needs them.
  [Bun install in CI](https://bun.com/docs/pm/cli/install#ci-cd)
- **Shell:** Use ShellCheck for supported shell dialects. Validate Zsh with
  Zsh-aware tooling such as `zsh -n`.
- **GitHub Actions:** Use repository-local zizmor to check owned workflows.
- **Containers:** Use Hadolint when the repository owns Dockerfiles, passing all
  owned Dockerfile paths and keeping any ignores narrow and explained.
- **Dependency vulnerabilities:** Consider repository-local OSV-Scanner for a
  repository with supported lockfiles or container images.
- **Secrets:** A Git repository needs an explicit secret-scanning decision. For
  new setup, consider Betterleaks with a redacted working-tree check. Keep an
  established Gitleaks or equivalent scanner unless migration is requested.
  History scans are explicit audit tasks, and live credential validation is
  enabled only when specifically requested.

Also consider tools implied by schemas, generated code, infrastructure,
documentation, dependency policy, licenses, and supply-chain requirements. Add
them from repository evidence rather than accumulating a universal checklist.

## Integration checks

- Confirm mise resolves its local configuration and reports no missing runtime
  or standalone tool versions.
- Confirm each ecosystem install succeeds from its committed manifest and
  lockfile without silently rewriting either.
- Run the read-only aggregate check, then inspect the diff for rewritten files
  or untracked generated artifacts.
- Validate task and CI syntax with the configured tools themselves.
- Keep secrets out of logs and summaries; report locations and rule identifiers,
  not raw findings.
- Report the inventory by ownership layer, version policy, command entry points,
  applicability decisions, and any remaining findings.
