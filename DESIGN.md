# Design policy

## Source and deployed files

This repository is the source of shared configuration.
`chezmoi apply` deploys ordinary configuration files and renders the templates
in `machine-setup/`. It also installs the global mise configuration and runs setup.

Editing a deployed file does not modify the repository's working tree, so an uncommitted local configuration experiment does not prevent `git pull`.
Use `chezmoi diff` to review configuration differences before applying changes.

When a deployed configuration change should be shared by every machine, import it with `chezmoi re-add` and commit the source change.
Frequently edited shared files remain regular source files so this workflow also applies to `.zprofile`, `.zshrc`, and `.gitconfig`.
Templates are limited to generated machine fragments and bootstrap logic.
Do not import temporary experiments or machine-only changes.

## Machine-specific configuration

Machine-specific configuration is split between generated fragments and unmanaged local extension files.

- **Generated fragments:** Files rendered from Git identity, a proxy, the Homebrew prefix, and other template data that shared configuration needs to load.
- **Local extension files:** Arbitrary configuration loaded by shared files and owned by the machine.

The generated fragments are `~/.config/dotfiles/shellenv.zsh`, `~/.config/git/machine.inc`, and mise's small `miserc.toml` profile selector.
Keeping template syntax out of the primary shell and Git files lets `chezmoi re-add` copy their edits directly into the checkout.

`.zprofile.local`, `.zshrc.local`, and `.gitconfig.local` are local extension files.
They are not generated from templates, so users can add any commands or configuration sections without a later `chezmoi apply` overwriting them.

Homebrew's default prefix is `/opt/homebrew` on Apple Silicon Macs and `/usr/local` on Intel Macs.
The shell configuration uses the `brewPrefix` derived from the operating system and architecture during initialization, then uses the `HOMEBREW_PREFIX` exported by `brew shellenv` for subsequent paths.
If Homebrew or mise is unavailable, guarded shell initialization leaves the shell usable instead of failing startup.

Secrets do not belong in template data or shared files.
Read them from a local extension file or the operating system's credential store when needed.

## Package profiles

The ordinary global `config.toml` declares shared tools and macOS applications.
The ordinary `config.personal.toml` declares FFmpeg, WebP utilities, and Steam.
`miserc.toml` selects the `personal` environment when `installPersonalPackages` is enabled.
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
Chezmoi installs the global configuration and runs its bootstrap phases.
Subsequent tool releases are installed with `mise up --global`; `mise run update` first updates mise itself, then also updates external Skills and other software.
Zsh extensions are Git checkouts declared in `[bootstrap.repos]` and sourced from the runtime directory under `~/.local/share/zsh`.
VS Code extensions are arguments of a mise task using the application's CLI directly.
Delegate installation state and extension updates to VS Code instead of maintaining a custom installer or diff parser.
Applying dotfiles installs missing entries; upgrades and removals are explicit maintenance operations.

## Selecting application settings

Track only intentional, reproducible settings.
Leave runtime state such as history, sessions, credentials, and caches unmanaged.
When an application provides a file-managed configuration interface, prefer it over internal storage.

Agent Skills are not authored here. Each lives in its own repository, including
the user's own Skills in ambi/skills, so that it can be edited, versioned, and
copied into other repositories in one place.
Skill repositories are Git checkouts declared in `[bootstrap.repos]`,
like the Zsh extensions, and the `skills:install` task links the declared Skill
directories into `~/.agents/skills`.
mise's `[skills]` declarations are not used because they fetch Skills one by one
through the GitHub API, which is slow and hits the anonymous rate limit.
The skills CLI is not used either: beyond copying files it only adds telemetry
and advisory audit requests, at the cost of a Node.js dependency. Claude Code shares the directory through
`~/.claude/skills`.
