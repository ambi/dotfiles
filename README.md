# dotfiles

mise deploys `machine-setup/` into `$HOME` and installs the declared software.
A `dot-` prefix becomes `.`. See [DESIGN.md](DESIGN.md) for how deployment works.

## Set up a new machine

Setup uses standalone mise 2026.12.19 or newer. The Rex cask requires macOS 15 or newer.
If the machine already uses chezmoi, follow the [migration steps](#move-a-machine-from-chezmoi-to-mise).

```shell
curl -fsSL https://mise.run | sh
export PATH="$HOME/.local/bin:$PATH"
git clone git@github.com:ambi/dotfiles.git ~/src/dotfiles
cd ~/src/dotfiles
mise trust
mise vars prompt
mise run apply
```

Enter your Git name and email. At the proxy prompt, press Enter for `none` or
enter a proxy URL. Install [VS Code extensions](#vs-code-extensions) separately.

On a personal machine, run `mise -E personal bootstrap --save-env` to add FFmpeg
and WebP tools. To deselect the profile, delete `~/.config/mise/miserc.local.toml`.

If an older standalone mise cannot load the config, run
`MISE_NO_CONFIG=1 mise self-update 2026.12.19 --no-plugins`.

## Daily operations

Deploy, inspect, and import dotfiles from the checkout, or pass
`-C ~/src/dotfiles` to mise.

| Task | Command |
| --- | --- |
| Deploy repository changes | `git pull && mise run apply` |
| Preview file changes | `mise dot diff` |
| Check files, packages, repositories, and Skill links | `mise run diff` |
| Import edited files into the checkout | `mise dot add --changed` |
| Upgrade mise and managed software | `mise run update` |
| Upgrade global CLI tools | `mise up --global` |
| Upgrade mise-owned apps and fonts | `mise run packages:upgrade` |
| Update Zsh plugins and Agent Skills | `mise run repos:update` |
| Run repository checks | `mise run check` |

Use `mise dot add ~/.vimrc` to import a single file, then review it with
`git diff`. `mise run diff` exits with an error when a declared item is missing
or differs. The cask check may query package metadata over the network.

`mise run apply` installs missing software and asks before overwriting edited
files. Set `MISE_YES=1` to approve changes in a noninteractive run.
`mise run update` starts with `mise self-update`. If Homebrew manages mise,
upgrade it with Homebrew and use the individual update commands above.

In Zsh, Ctrl-P and Ctrl-N search history by prefix. Run `y` to open Yazi and
change to its final directory when it exits.

### Machine-specific settings

In the checkout, use `mise vars` to see the current values and
`mise vars NAME=VALUE` followed by `mise run apply` to change them.
Use `dotfiles_name` and `dotfiles_email` for Git identity, `dotfiles_proxy` for
the proxy URL (`none` to clear it), and `dotfiles_brew_prefix` to override the
Homebrew prefix.

Edit `~/.zprofile.local` for login-shell settings, `~/.zshrc.local` for interactive
Zsh settings, and `~/.gitconfig.local` for local Git overrides.

### Store app passwords and API tokens

`mise run apply` installs KeePassXC on macOS. Open KeePassXC, create a database
with a strong master password, and save the `.kdbx` file outside this checkout.
To use the same database on multiple Macs, save it in iCloud Drive or an existing
synced folder.

Open the database in KeePassXC to add or retrieve app passwords and API tokens.
Keep using Google Password Manager for browser sign-ins.

### Window management on macOS

On macOS 27 or newer, `mise run apply` installs Hammerspoon 2 in `~/Applications`
and deploys `~/.config/Hammerspoon2/init.js`. Earlier versions
get Rectangle instead. Open Hammerspoon 2, set its config location to that file if it differs, and allow it under
Privacy & Security > Accessibility. Choose Reload Config from its menu after
deploying a change.

`mise run apply` does not uninstall replaced apps. Uninstall Karabiner-Elements,
which this repository no longer manages, and uninstall Rectangle after upgrading
to macOS 27, because their shortcuts conflict with Hammerspoon 2.

### Recover disk space on macOS

Preview with `mise run disk:clean`. Run `mise run disk:clean -- --apply` to clear
the Go build, golangci-lint, and mise caches and unused build cache for a local
Docker engine. The task also runs TRIM for the default Colima profile.

## VS Code extensions

Run once on macOS after setup. On a managed Mac, include only approved
extension IDs. The bundled CLI works without a VS Code sign-in.

```shell
"/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" \
  --install-extension bierner.markdown-mermaid \
  --install-extension bpruitt-goddard.mermaid-markdown-syntax-highlighting \
  --install-extension cardinal90.multi-cursor-case-preserve \
  --install-extension golang.go \
  --install-extension jebbs.plantuml \
  --install-extension narsenico.vscode-progressive-increment \
  --install-extension sgryjp.japanese-word-handler \
  --install-extension tamasfe.even-better-toml \
  --install-extension typespec.typespec-vscode \
  --install-extension yeannylam.recenter-top-bottom \
  --install-extension yzhang.markdown-all-in-one
```

Edit the IDs above to change the list. To remove an installed extension on an
existing Mac, use the same CLI with `--uninstall-extension ID`.

## Edit the shared configuration

- In the [global mise config](machine-setup/dot-config/mise/config.toml), use
  `[tools]` for CLI tools and `[bootstrap.packages]` for macOS apps and fonts.
  After `mise use -g TOOL`, import the config with `mise dot add ~/.config/mise/config.toml`.
- To add an Agent Skill, declare its link in `[dotfile_groups.skills.entries]`
  and its repository in `[bootstrap.repos]` if new. Run `mise run apply`.
  After removing a declaration, run `mise run apply` before `mise dot apply --prune`.
- Edit the [shared agent instructions](machine-setup/dot-agents/AGENTS.md).
  For shared Claude Code settings, edit the [source JSON](machine-setup/dot-claude/settings.json).
  It is merged into the local file during deployment.

See the [development guide](docs/development/README.md) and the
[repository instructions](AGENTS.md) for work on this repository.

## Migration

### Move a machine from chezmoi to mise

1. From the checkout, run `git switch --detach c51a224` and `chezmoi apply`.
   Note `name`, `email`, `proxy`, and `installPersonalPackages` from `chezmoi data`.
2. Run `git switch main && git pull` and `mise trust`. Save the values using
   `mise vars prompt` or `mise vars dotfiles_name="NAME" dotfiles_email="EMAIL" dotfiles_proxy="PROXY"`.
   Use `none` for an empty proxy.
3. Review `mise dot diff` and run `mise run apply`. If `installPersonalPackages`
   was true, run `mise -E personal bootstrap --save-env`.
4. Verify the migration with `mise run diff` before deleting `~/.config/chezmoi`
   and uninstalling chezmoi with `mise uninstall --all chezmoi`.

To roll back before removing chezmoi, run `git switch --detach c51a224` and
`mise exec chezmoi -- chezmoi apply --force`.

### Existing Homebrew installations

After setup, confirm replacements with `mise which TOOL` before removing Homebrew CLIs.
Homebrew-owned casks keep their ownership. To transfer a specific app, quit it,
run `brew uninstall --cask NAME` without `--zap`, then run
`mise bootstrap packages apply brew-cask:NAME --yes`. Reinstalled apps may need
their macOS permissions granted again.
