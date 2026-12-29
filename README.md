# dotfiles

- `machine-setup/` contains the files [chezmoi](https://www.chezmoi.io/) deploys
  into `$HOME`, including shared configuration, machine-specific templates,
  and the global [mise](https://mise.jdx.dev/) configuration.

Agent Skills, including the ones authored here before, live in their own
repositories (such as [ambi/skills](https://github.com/ambi/skills)); this
repository declares which of them to link into `$HOME`.

For work on this repository itself, `.agents/skills/` and `docs/development/`
hold copies of the issue workflow Skills and development guides from ambi/skills.
[AGENTS.md](AGENTS.md) holds the settings they use. Chezmoi does not deploy these files.

The detailed rationale and the boundary between shared and machine-specific settings are documented in [DESIGN.md](DESIGN.md).

## Set up a new machine

```shell
sh -c "$(curl -fsLS https://get.chezmoi.io)" -- \
    init --apply --purge-binary \
    git@github.com:ambi/dotfiles.git \
    --source "$HOME/src/dotfiles"
```

The bootstrap installer runs a temporary chezmoi binary and removes it after the apply.
The initial run prompts for the Git name, email address, optional HTTP proxy, and whether to install personal packages.
The before script installs the required mise release or updates an older
standalone copy at `~/.local/bin/mise`. Chezmoi deploys the configuration and
invokes the software bootstrap when its declarations change.
mise installs chezmoi itself, tools, applications,
fonts, Zsh plugins, VS Code extensions, and Agent Skills.
Setup requires mise 2026.12.3 or newer and works without Homebrew.
If an older standalone mise already refuses to load the new configuration, run
`MISE_NO_CONFIG=1 mise self-update 2026.12.3 --no-plugins`.
Naming the release skips mise's minimum-release-age filter.
Personal machines additionally install FFmpeg, WebP utilities, and Steam.

## Daily operations

After setup, run `mise run update` from any directory to update mise itself, CLI tools,
external Agent Skills, apps, fonts, Zsh plugins, and VS Code extensions.
The global configuration in `~/.config/mise/` supplies the lists.

| Task | Command |
|---|---|
| Deploy changes under `machine-setup/` | `git pull && chezmoi apply` from the checkout |
| Preview configuration changes | `chezmoi diff` |
| Audit all managed local state | `dotfiles-diff` |
| Edit and deploy a shared configuration file | `chezmoi edit --apply ~/.zshrc` |
| Import an edited configuration file into the checkout | `chezmoi re-add ~/.vimrc` |
| Upgrade tools, external skills, apps, fonts, Zsh plugins, and VS Code extensions | `mise run update` |
| Upgrade global CLI tools only | `mise up --global` |
| Upgrade applications and fonts | `mise run packages:upgrade` |
| Upgrade Zsh plugins and external Agent Skill repositories | `mise run repos:update` |
| List installed VS Code extensions | `mise run vscode:list` |
| Upgrade installed VS Code extensions | `mise run vscode:upgrade` |
| Preview macOS development cache cleanup | `mise run disk:clean` |
| Check shared configuration state | `chezmoi verify` |
| Run repository checks | `mise run check` from the checkout |

`dotfiles-diff` checks chezmoi-managed files and pending setup scripts,
tools, bootstrap packages and repos, and
whether the installed external Skills match the declarations.
It does not install, update, or remove software, and exits with 0 when everything
matches, 1 when it finds drift, and 2 when a check cannot complete.
The cask status check may fetch package metadata over the network.
Available package or tool upgrades are not configuration drift.
Legacy Homebrew packages outside the mise declarations are not audited.
Chrome and Steam are installed by dedicated tasks and are also outside the package audit.
VS Code extensions are managed by the editor's CLI; their installed set is not
compared automatically with the task's declarations.

Editing a deployed file changes only the copy under `$HOME`. Review differences
or import a change that belongs in the shared configuration:

```shell
chezmoi diff ~/.vimrc
chezmoi re-add ~/.vimrc
git diff
```

The same commands work for `.zprofile`, `.zshrc`, and `.gitconfig`.
Run apply in a terminal to review any overwrite prompts.
For generated files, change the chezmoi prompt values or templates.

### Recover disk space on macOS

Run `mise run disk:clean` to see the current free space and how much disk space
the Go build, golangci-lint, and mise caches use under `~/Library/Caches`. When
the listed caches are large, run `mise run disk:clean -- --apply`. The task
uses each tool's cache cleanup command and shows the free space afterward.

When the active Docker endpoint is a local Unix socket, the task also shows
how much build cache Docker can reclaim. With `--apply`, it removes the
local engine's unused build cache. This works with Docker Desktop and Colima.
For Colima's default profile, it also runs TRIM on the data disk to return
free space to macOS. Docker images and volumes are kept.

The task also shows Docker's estimates for optional cleanup with
`docker system prune`. It lists reclaimable container and build cache space,
the number of dangling images, and the image space Docker reports for the
broader `docker system prune -a`. With `--apply`, these estimates reflect
the remaining usage after build cache cleanup. For the default Colima
profile, it also shows the command to return free space to macOS after a
manual prune.

Run cleanup between builds, lint runs, and tool installs. The next run may
take longer while the tools rebuild or download their cached data. Go module
downloads, Go fuzzing inputs, and installed mise tools are kept.

## Machine-specific settings

The generated chezmoi configuration stores the values needed to render three machine-specific fragments:

- `~/.config/dotfiles/shellenv.zsh` contains the Homebrew environment and optional proxy.
- `~/.config/git/machine.inc` contains Git identity, the ghq root, and optional proxy.
- `~/.config/mise/miserc.toml` selects the mise package profile.

`.zprofile` and `.gitconfig` load these fragments, while the frequently edited shared files remain regular files.

| Variable | Purpose |
|---|---|
| `name` | Git `user.name` |
| `email` | Git `user.email` |
| `proxy` | Proxy settings in `.zprofile` and `.gitconfig`; an empty value omits them |
| `brewPrefix` | Homebrew prefix derived from the OS and architecture |
| `installPersonalPackages` | Whether FFmpeg, WebP utilities, and Steam are installed |

Run `chezmoi init --prompt` to answer the prompts again.
Existing installations made before `installPersonalPackages` was added treat it as `false` until the configuration is regenerated or edited.

Arbitrary per-machine configuration belongs in files that chezmoi intentionally does not manage:

- `~/.zprofile.local` for login-shell environment variables and commands
- `~/.zshrc.local` for interactive-shell aliases, functions, and commands
- `~/.gitconfig.local` for any Git sections or overrides

The shared shell and Git configuration loads these files when present.
Create and edit them directly; `chezmoi apply` will not overwrite them.
These local extension files cannot be imported as-is because they are intentionally outside the managed set.
Move a setting into the corresponding shared file when it should become portable.
Do not store secrets in tracked files.

## Shell behavior

`.zprofile` initializes the generated package-prefix and proxy environment, places `~/.local/bin` on `PATH`, and exposes mise shims to login-shell commands.
`.zshrc` performs full mise activation and contains only interactive behavior such as completion, history, key bindings, and the prompt.

mise clones the three Zsh plugin repositories into `~/.local/share/zsh/`.
The completions `src` directory is added before `compinit`, autosuggestions are
sourced afterwards, and syntax highlighting is sourced last.
Applying dotfiles does not pull new plugin versions; use `mise run repos:update`.

History search is zsh's own prefix search on `^P` and `^N`.
Run `y` instead of `yazi` when the shell should change to Yazi's final directory on exit.
The prompt reports the current Git branch, an in-progress operation such as a merge or rebase, a yellow `!` for staged changes, and a red `+` for unstaged ones.
It collects all of this from a single `git status --porcelain=v2` call rather than from `vcs_info`, which spawned a Git process per question and cost more for the branch name alone.
Untracked files are excluded so the check never scans beyond the index and tracked worktree entries.

## Managed application settings

Only portable, intentional settings are tracked.
Application history, sessions, credentials, caches, and generated state stay local.

- Chezmoi deploys Karabiner and VS Code settings as regular files on macOS.
- `~/.claude/settings.json` is not tracked because its local UI state and plugin enablement do not make plugin installation reproducible.

## Coding agents and Agent Skills

`~/.claude` and `~/.codex` contain history, sessions, and other application state, so only selected files are managed.

Chezmoi installs the global mise configuration and links `~/.claude/skills`
to `~/.agents/skills`.

Instructions shared by every coding agent live in `~/.agents/AGENTS.md`.
`~/.claude/CLAUDE.md` imports that file, and `~/.codex/AGENTS.md` links to it.
Put Claude-only instructions in `CLAUDE.md` below the import. After editing a
deployed file, run `chezmoi re-add` on it.

Skills come from Git repositories that `[bootstrap.repos]` clones under
`~/.local/share/agent-skills/`. The `skills:install` task lists each Skill's
directory in those repositories and links it into `~/.agents/skills/`.
It removes links that no declaration names, including those left by mise's
former `[skills]` support. To add or remove an external Skill, edit the list in
`machine-setup/dot_config/mise/tasks/skills/executable_install`; for a new
repository, also add it to `[bootstrap.repos]`. Then run `chezmoi apply`.
`mise run repos:update` pulls new Skill revisions, and `dotfiles-diff`
reports missing, broken, or undeclared links.

## Package management

`machine-setup/dot_config/mise/` supplies the global mise configuration and
profile declarations. After `mise use -g TOOL`, import the change into the checkout:

```shell
chezmoi re-add ~/.config/mise/config.toml
```

`miserc.toml` selects mise's `personal` environment when
`installPersonalPackages` is enabled. That loads `config.personal.toml` in every
directory, while `mise use -g` continues writing to the common `config.toml`.
`MISE_ENV`, `mise -E`, and project environment selections can override the machine
default. Check the active files with `mise config` when using those overrides.

| Software | Declaration and installation |
|---|---|
| Shared CLI tools, including chezmoi, Claude Code, Codex | Global `[tools]` |
| Personal FFmpeg and WebP utilities | `config.personal.toml` tools |
| macOS apps and fonts | `[bootstrap.packages]` with `brew-cask:` entries |
| Chrome, with updates owned by Chrome itself | `chrome:install` task activates the `chrome-install` environment |
| Personal Steam, with updates owned by Steam itself | `steam:install` task activates the `steam-install` environment |
| Zsh plugins | `[bootstrap.repos]` |
| VS Code extensions | `vscode:install` task in the global `config.toml` |
| External Agent Skills | `[bootstrap.repos]` and the `skills:install` task |
| Repository validators | Repository-local `mise.toml` |

The [Conda backend](https://mise.jdx.dev/dev-tools/backends/conda.html) installs
FFmpeg and WebP with their dependencies; no separate Conda installation is needed.
Check your normal media conversions after migration because FFmpeg's codec
configuration can differ from the Homebrew build.

The [cask manager](https://mise.jdx.dev/bootstrap/packages/brew.html) uses
Homebrew's package metadata and downloads directly, without installing or invoking brew.
Application bundles go into `/Applications`; fonts use the cask's font artifacts.
mise attempts to adopt existing app bundles in place.
The shell exposes the cask manager's prefix for linked commands even when brew is absent.

The [`rex-app` cask](https://formulae.brew.sh/cask/rex-app) requires macOS 15
or newer. mise installs the cask's CLI link and shell completions.
Rex can also update itself.

When software declarations change, `chezmoi apply` reruns mise's global
bootstrap to install missing packages, repos, CLI tools, and skills. The
bootstrap task also sets up Chrome and VS Code extensions.
VS Code receives all declared extension IDs in one CLI invocation and decides
which are already installed. No separate extension installer or parser is maintained.
`vscode:upgrade` uses the native `--update-extensions` command, which updates all
installed extensions, including ones installed locally. The editor's normal automatic
updates also remain available. These tasks use the macOS app's bundled CLI and
skip execution on other platforms; a `code` command on PATH is not required.

The personal profile controls installation; turning it off does not uninstall software.
ShellCheck validates the POSIX shell scripts, Zsh checks its startup files with
`zsh -n`, and Betterleaks scans the working tree with findings redacted.

### Existing Homebrew installations

Applying this migration does not uninstall any Homebrew package.
After `chezmoi apply`, verify the new CLI paths with `mise which chezmoi`,
`mise which claude`, and `mise which codex` before removing their old Homebrew installations.
Personal machines should also verify `mise which ffmpeg` and `mise which cwebp`.

Existing Homebrew-owned casks satisfy mise's declaration, but ownership does not
transfer: mise skips upgrading them, and Homebrew remains responsible for their lifecycle.
To transfer an app, close it, uninstall that cask without `--zap`, and install it
through mise. For example:

```shell
brew uninstall --cask visual-studio-code
mise bootstrap packages apply brew-cask:visual-studio-code --yes
```

Repeat only for the casks you intend to migrate. Reinstalling an application may
require regranting its macOS permissions. Do not run a blanket Homebrew cleanup
or uninstall Homebrew until all remaining package ownership has been reviewed.

## Updating installed packages

Installation and upgrade are deliberately separate operations.
`chezmoi apply` installs missing tools, apps, plugins, and extensions without upgrading existing versions.
Absorbing new versions is therefore a manual maintenance step.

### mise

ax is managed by the global mise configuration using the
[GitHub backend](https://mise.jdx.dev/dev-tools/backends/github.html), which downloads
the standalone binary from [upstream releases](https://github.com/yusukebe/ax/releases).
It uses neither Homebrew nor a separately installed Bun runtime.
mise automatically selects the release asset for the operating system and
native architecture; the downloaded executable is exposed as `ax`.

| Platform | Release asset |
|---|---|
| Apple Silicon Mac | `ax-darwin-arm64` |
| Intel Mac | `ax-darwin-x64` |
| Linux x86_64 | `ax-linux-x64` |
| Linux ARM64 | `ax-linux-arm64` |

Run `chezmoi apply` to deploy the declaration and install ax with the existing
mise installation hook. Subsequent ax updates use `mise upgrade github:yusukebe/ax`.

```shell
mise outdated
mise up --global
```

The tracked tools are pinned to moving targets such as `latest` and `lts`, so `mise upgrade` installs the newest matching version without any configuration edit.
Use `mise up` in the checkout to also update repository validators.
Use `mise upgrade --bump` only for tools pinned to a fixed version, because it rewrites the version in the configuration file.
`mise prune` removes installed versions that no configuration references any more.

mise itself is installed by the standalone installer on new machines.
`mise run update` runs `mise self-update` first, so the remaining steps use the new release.
Releases younger than mise's minimum release age (24 hours by default) are skipped.
A Homebrew-managed mise must be updated with Homebrew, and the self-update step may
fail and stop the task there until it is replaced by a standalone installation.

Applications, fonts, plugins, and extensions have their own update commands:

```shell
mise run packages:upgrade
mise run repos:update
mise run vscode:upgrade
```

`packages:upgrade` updates only mise-owned casks. Use Homebrew for casks whose
ownership has not yet been transferred. Removed declarations do not uninstall apps or extensions.

Chrome is installed by `chrome:install`, which runs during bootstrap and
`packages:install`. Its cask declaration is active in the `chrome-install`
environment. The task activates that environment only for `apply`.
Normal bulk upgrades leave updates to Chrome itself, and prune recognizes
the declaration across environments. An existing Homebrew-owned
Chrome should stay pinned with `brew pin --cask google-chrome`; this does not
stop Chrome's own updater. mise does not create or transfer Homebrew pins.

Steam follows the same pattern on personal machines. Its declaration in
`config.personal.toml` is active in the `steam-install` environment, and
`steam:install` applies it during bootstrap and `packages:install`.
Steam updates itself, so bulk upgrades skip it. mise's `brew-cask:` backend
does not yet unpack the Steam cask's nested archive, so `steam:install` fails on
a machine without Steam until mise supports it; install it with Homebrew there.

### Agent Skills

```shell
mise run repos:update
```

This pulls the external Skill repositories together with the Zsh plugins.
