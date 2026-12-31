# Design policy

## Source and deployed files

This repository is the source of shared configuration.
mise is the only tool it needs: the repository's `mise.toml` declares how `machine-setup/` maps to `$HOME`, and the deployed global mise configuration declares the software.
Files are deployed as copies, so editing a deployed file does not modify the repository's working tree and an uncommitted local experiment does not prevent `git pull`.
Use `mise dot diff` to review configuration differences before applying changes.

When a deployed configuration change should be shared by every machine, import it with `mise dot add` and commit the source change.
Frequently edited shared files remain regular source files so this workflow also applies to `.zprofile`, `.zshrc`, and `.gitconfig`.
Templates are limited to generated machine fragments.
Do not import temporary experiments or machine-only changes.

The `home` group walks `machine-setup/` in `copy` mode, where a `dot-` prefix keeps the sources visible.
macOS-only files are separate entries because a group has no operating system condition.
Those entries name one file each: `mise dot add --changed` skips directory copies outside a group.

The `apply` task deploys `~/.config/mise` before it runs `mise bootstrap`.
Bootstrap reads the global configuration when it starts and deploys dotfiles after packages and repositories, so a single run would miss new declarations.
Deploying everything first would fail instead, because Skill links need the repositories that bootstrap clones.

Three alternatives in mise do not fit this workflow.
Symlinks, including linking `~/.config/mise` to the checkout with `--config-dir`, turn every local edit and `mise use -g` into a working tree change.
Tracked files (`mise dot track`) record history automatically in a repository of their own, while changes here are selected and committed by hand.

## Machine-specific configuration

Machine-specific configuration is split between generated fragments and unmanaged local extension files.

- **Generated fragments:** Files rendered from Git identity, a proxy, and the Homebrew prefix that shared configuration needs to load.
- **Local extension files:** Arbitrary configuration loaded by shared files and owned by the machine.

The generated fragments are `~/.config/dotfiles/shellenv.zsh` and `~/.config/git/machine.inc`.
Their values are mise `[vars]` with a `prompt`, whose answers mise keeps in its state directory. The names start with `dotfiles_` because mise shares answers between projects by name.
Keeping template syntax out of the primary shell and Git files lets `mise dot add` copy their edits directly into the checkout.

`.zprofile.local`, `.zshrc.local`, and `.gitconfig.local` are local extension files.
They are not generated from templates, so users can add any commands or configuration sections without a later `mise run apply` overwriting them.

Homebrew's default prefix is `/opt/homebrew` on Apple Silicon Macs and `/usr/local` on Intel Macs.
The shell configuration uses the `dotfiles_brew_prefix` derived from the operating system and architecture, then uses the `HOMEBREW_PREFIX` exported by `brew shellenv` for subsequent paths.
If Homebrew or mise is unavailable, guarded shell initialization leaves the shell usable instead of failing startup.

Secrets do not belong in `[vars]` or shared files.
Read them from a local extension file or the operating system's credential store when needed.

## Package profiles

The ordinary global `config.toml` declares shared tools and macOS applications.
The ordinary `config.personal.toml` declares FFmpeg, WebP utilities, and Steam.
On personal machines, `miserc.local.toml`, written by `mise bootstrap --save-env`, selects the `personal` environment.
Package declarations remain directly importable after `mise use -g`.

This profile controls installation and does not remove packages that are already present.
After changing a machine's profile, inspect and uninstall packages that are no longer wanted.

Record package changes in the common or personal TOML file according to their scope.
CLI tools use `[tools]`; macOS applications and fonts use `[bootstrap.packages]` with `brew-cask:` entries.
The latter uses Homebrew metadata but downloads and installs directly through mise.
Existing Homebrew-owned casks remain Homebrew-owned until explicitly uninstalled and reinstalled with mise.
Chrome's cask declaration applies in the `chrome-install` environment.
The `chrome:install` task enables that environment for `apply` during bootstrap
and `packages:install`. Chrome handles updates on every machine. Prune recognizes
the declaration across environments. Existing Homebrew pins remain local
Homebrew state. The normal package drift audit excludes Chrome.
Steam's personal declaration applies in the `steam-install` environment in the same way.
The `steam:install` task enables it only when the `personal` environment is active.
Steam handles its own updates, and the package drift audit excludes it.

Versioned development CLIs belong in mise when its registry provides a supported backend.
Tools needed everywhere belong in the global mise configuration, while repository-only validators belong in the repository's `mise.toml`.
Subsequent tool releases are installed with `mise up --global`; `mise run update` first updates mise itself, then also updates external Skills and other software.
Zsh extensions are Git checkouts declared in `[bootstrap.repos]` and sourced from the runtime directory under `~/.local/share/zsh`.
VS Code extensions are arguments of a mise task using the application's CLI directly.
Delegate installation state and extension updates to VS Code instead of maintaining a custom installer or diff parser.
Applying dotfiles installs missing entries; upgrades and removals are explicit maintenance operations.

## Selecting application settings

Track only intentional, reproducible settings.
Leave runtime state such as history, sessions, credentials, and caches unmanaged.
When an application provides a file-managed configuration interface, prefer it over internal storage.
When an application keeps shared settings and local state in one file, as Claude Code does in `~/.claude/settings.json`, merge only the shared keys into it.

Agent Skills are not authored here. Each lives in its own repository, including
the user's own Skills in ambi/skills, so that it can be edited, versioned, and
copied into other repositories in one place.
Skill repositories are Git checkouts declared in `[bootstrap.repos]`,
like the Zsh extensions, and the `skills` dotfile group links the declared Skill
directories into `~/.agents/skills`.
mise's `[skills]` declarations are not used because they fetch Skills one by one
through the GitHub API, which is slow and hits the anonymous rate limit.
The skills CLI is not used either: beyond copying files it only adds telemetry
and advisory audit requests, at the cost of a Node.js dependency. Claude Code shares the directory through
`~/.claude/skills`.
