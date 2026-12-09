#!/bin/sh
set -eu

SOURCE_REPO=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
TEST_DIR=$(mktemp -d)
REPO="$TEST_DIR/source"
DEST="$TEST_DIR/home"
CONFIG="$TEST_DIR/chezmoi.toml"
MISE_SCRIPT="$TEST_DIR/mise-tools.sh"
LOCAL_TASK="$DEST/.config/mise/tasks/skills/local"
EXTERNAL_TASK="$DEST/.config/mise/tasks/skills/install"
trap 'rm -rf "$TEST_DIR"' EXIT

# Keep mise's project discovery outside the real home directory.
mkdir -p "$REPO"
cp -R "$SOURCE_REPO/skills" "$SOURCE_REPO/machine-setup" \
    "$SOURCE_REPO/.chezmoiroot" "$SOURCE_REPO/mise.toml" "$REPO"

run_test_in_home() {
    env -u MISE_ENV \
        HOME="$DEST" \
        MISE_CONFIG_DIR="$DEST/.config/mise" \
        MISE_STATE_DIR="$TEST_DIR/mise-state" \
        MISE_DATA_DIR="$TEST_DIR/mise-data" \
        MISE_CACHE_DIR="$TEST_DIR/mise-cache" \
        MISE_OFFLINE=true \
        MISE_TASK_RUN_AUTO_INSTALL=false \
        MISE_TASK_SHOW_FULL_CMD=true \
        "$@"
}

run_test_mise() {
    run_test_in_home mise -C "$DEST" "$@"
}

# Reproduce a dangling link from an installation that predates copy deployment.
mkdir -p "$DEST/.agents/skills/external"
ln -s "$REPO/link/.zshrc" "$DEST/.zshrc"
ln -s "$REPO/link/.agents/skills/commit" "$DEST/.agents/skills/commit"
printf '%s\n' external >"$DEST/.agents/skills/external/SKILL.md"

chezmoi \
    --config "$CONFIG" \
    --source "$REPO" \
    --working-tree "$REPO" \
    --destination "$DEST" \
    --override-data '{"name":"Test User","email":"test@example.com","proxy":"","brewPrefix":"/opt/homebrew","installPersonalPackages":false}' \
    apply \
    --exclude scripts \
    --force

run_test_in_home "$LOCAL_TASK"

# Chezmoi deploys ordinary configuration and global mise deploys local skills.
[ -f "$DEST/.zshrc" ]
[ ! -L "$DEST/.zshrc" ]
[ ! -L "$DEST/.agents/skills/commit" ]
cmp "$REPO/skills/commit/SKILL.md" "$DEST/.agents/skills/commit/SKILL.md"
cmp "$REPO/skills/ast-grep/references/rule_reference.md" \
    "$DEST/.agents/skills/ast-grep/references/rule_reference.md"
[ "$(cat "$DEST/.agents/skills/external/SKILL.md")" = external ]
[ -L "$DEST/.claude/skills" ]
[ "$DEST/.claude/skills" -ef "$DEST/.agents/skills" ]
[ -x "$DEST/.claude/statusline-command.sh" ]
[ -x "$DEST/.local/bin/dotfiles-diff" ]
if [ "$(uname -s)" = Darwin ]; then
    cmp "$REPO/machine-setup/private_Library/private_Application Support/private_Code/User/settings.json" \
        "$DEST/Library/Application Support/Code/User/settings.json"
    [ "$(stat -f '%Lp' "$DEST/.config/karabiner/karabiner.json")" = 600 ]
else
    [ ! -e "$DEST/Library/Application Support/Code/User/settings.json" ]
    [ ! -e "$DEST/.config/karabiner/karabiner.json" ]
fi
[ -z "$(run_test_mise dot diff "$DEST/.agents/skills")" ]

# Source-only updates appear in mise's diff and deploy directly from the checkout.
printf '\n# local skill revision\n' >>"$REPO/skills/commit/SKILL.md"
run_test_mise dot diff "$DEST/.agents/skills" >"$TEST_DIR/local-skills.diff"
grep -Fq '+# local skill revision' "$TEST_DIR/local-skills.diff"
run_test_in_home "$LOCAL_TASK" --yes
cmp "$REPO/skills/commit/SKILL.md" "$DEST/.agents/skills/commit/SKILL.md"

# External Skills link to repository checkouts and replace mise's former links.
skill_repos="$DEST/.local/share/agent-skills"
sed -n '/^declared()/,/^}/p' "$EXTERNAL_TASK" | grep -E '^[a-z0-9-]+/' >"$TEST_DIR/declared-skills"
while IFS= read -r skill; do
    mkdir -p "$skill_repos/$skill"
    printf '%s\n' "$skill" >"$skill_repos/$skill/SKILL.md"
done <"$TEST_DIR/declared-skills"
mkdir -p "$skill_repos/ax/skills/old-extra" "$TEST_DIR/mise-data/skills/ax/ax"
printf '%s\n' old >"$skill_repos/ax/skills/old-extra/SKILL.md"
printf '%s\n' 'mise ax' >"$TEST_DIR/mise-data/skills/ax/ax/SKILL.md"
ln -s "$TEST_DIR/mise-data/skills/ax/ax" "$DEST/.agents/skills/ax"
ln -s "$skill_repos/ax/skills/old-extra" "$DEST/.agents/skills/old-extra"
printf '%s\n' '{}' >"$DEST/.agents/skills/.mise-skills.json"
if run_test_in_home "$EXTERNAL_TASK" --check >"$TEST_DIR/skills.log" 2>&1; then exit 1; fi
grep -q 'ax is not linked' "$TEST_DIR/skills.log"
grep -q 'Undeclared external Agent Skill link .*/old-extra' "$TEST_DIR/skills.log"
[ -L "$DEST/.agents/skills/ax" ]

# A real directory at a declared name is left alone.
mkdir "$DEST/.agents/skills/tdd"
if run_test_in_home "$EXTERNAL_TASK" >"$TEST_DIR/skills.log" 2>&1; then exit 1; fi
grep -q 'tdd is blocked' "$TEST_DIR/skills.log"
[ ! -L "$DEST/.agents/skills/tdd" ]
rmdir "$DEST/.agents/skills/tdd"

run_test_in_home "$EXTERNAL_TASK"
[ "$(cat "$DEST/.claude/skills/ax/SKILL.md")" = ax/skills/ax ]
[ "$(cat "$DEST/.claude/skills/tdd/SKILL.md")" = mattpocock-skills/skills/engineering/tdd ]
[ ! -e "$DEST/.agents/skills/old-extra" ] && [ ! -L "$DEST/.agents/skills/old-extra" ]
[ ! -e "$DEST/.agents/skills/.mise-skills.json" ]
[ "$(cat "$TEST_DIR/mise-data/skills/ax/ax/SKILL.md")" = 'mise ax' ]
[ "$(cat "$DEST/.agents/skills/external/SKILL.md")" = external ]
run_test_in_home "$EXTERNAL_TASK" --check

# A Skill moved or removed upstream shows up as drift.
rm "$skill_repos/ax/skills/ax/SKILL.md"
if run_test_in_home "$EXTERNAL_TASK" --check >"$TEST_DIR/skills.log" 2>&1; then exit 1; fi
grep -q 'ax/skills/ax is missing from its repository' "$TEST_DIR/skills.log"
printf '%s\n' ax/skills/ax >"$skill_repos/ax/skills/ax/SKILL.md"
run_test_in_home "$EXTERNAL_TASK" --check

# Unmanaged local extension files are neither required nor generated.
[ ! -e "$DEST/.zshrc.local" ]
[ ! -e "$DEST/.zprofile.local" ]
[ ! -e "$DEST/.gitconfig.local" ]

grep -q '.zshrc.local' "$DEST/.zshrc"
grep -q '.zprofile.local' "$DEST/.zprofile"
grep -q 'path = .gitconfig.local' "$DEST/.gitconfig"
grep -q 'path = .config/git/machine.inc' "$DEST/.gitconfig"
grep -q 'name = "Test User"' "$DEST/.config/git/machine.inc"

# Git accepts the generated include and resolves shared defaults through it.
[ "$(HOME="$DEST" git config --global --includes --get user.name)" = "Test User" ]
[ "$(HOME="$DEST" git config --global --includes --get user.email)" = "test@example.com" ]
[ "$(HOME="$DEST" git config --global --includes --get fetch.prune)" = true ]
[ "$(HOME="$DEST" git config --global --includes --get merge.conflictStyle)" = zdiff3 ]
[ "$(HOME="$DEST" git config --global --includes --get push.autoSetupRemote)" = true ]

# Once created by a user, arbitrary local extensions survive later applies.
printf '%s\n' '# local zprofile' >"$DEST/.zprofile.local"
printf '%s\n' '# local zshrc' >"$DEST/.zshrc.local"
printf '%s\n' '# local gitconfig' >"$DEST/.gitconfig.local"
chezmoi \
    --config "$CONFIG" \
    --source "$REPO" \
    --working-tree "$REPO" \
    --destination "$DEST" \
    --override-data '{"name":"Test User","email":"test@example.com","proxy":"","brewPrefix":"/opt/homebrew","installPersonalPackages":false}' \
    apply \
    --exclude scripts \
    --force
[ "$(cat "$DEST/.zprofile.local")" = '# local zprofile' ]
[ "$(cat "$DEST/.zshrc.local")" = '# local zshrc' ]
[ "$(cat "$DEST/.gitconfig.local")" = '# local gitconfig' ]

# Frequently edited shared files are copied unchanged.
for target in zprofile zshrc gitconfig; do
    cmp "$REPO/machine-setup/dot_$target" "$DEST/.$target"
done

# Intel Macs use /usr/local for cask CLIs and can opt into personal tools/apps.
INTEL_DATA='{"name":"Intel User","email":"intel@example.com","proxy":"","brewPrefix":"/usr/local","installPersonalPackages":true}'
chezmoi \
    --config "$CONFIG" \
    --source "$REPO" \
    --working-tree "$REPO" \
    --override-data "$INTEL_DATA" \
    --output "$TEST_DIR/shellenv.zsh" \
    execute-template --file "$REPO/machine-setup/dot_config/dotfiles/shellenv.zsh.tmpl"
chezmoi \
    --config "$CONFIG" \
    --source "$REPO" \
    --working-tree "$REPO" \
    --override-data "$INTEL_DATA" \
    --output "$TEST_DIR/packages.sh" \
    execute-template --file "$REPO/machine-setup/.chezmoiscripts/run_onchange_before_10-install-packages.sh.tmpl"
chezmoi \
    --config "$CONFIG" \
    --source "$REPO" \
    --working-tree "$REPO" \
    --override-data "$INTEL_DATA" \
    --output "$MISE_SCRIPT" \
    execute-template --file "$REPO/machine-setup/.chezmoiscripts/run_onchange_after_20-install-mise-tools.sh.tmpl"
grep -q '/usr/local/bin/brew.*shellenv' "$TEST_DIR/shellenv.zsh"
grep -q 'mise.run' "$TEST_DIR/packages.sh"
if grep -q 'brew bundle\|Homebrew/install' "$TEST_DIR/packages.sh"; then exit 1; fi
grep -Fq "mise -C \"\$HOME\" bootstrap --only packages,repos,tools,task --yes" "$MISE_SCRIPT"

# A standalone mise from before the Skill feature must update before config loads.
BOOTSTRAP_HOME="$TEST_DIR/bootstrap-home"
mkdir -p "$BOOTSTRAP_HOME/.local/bin"
cat >"$BOOTSTRAP_HOME/.local/bin/mise" <<'EOF'
#!/bin/sh
set -eu
[ "${MISE_NO_CONFIG:-}" = 1 ]
case "$1" in
    version) printf '%s macos-arm64\n' "$BOOTSTRAP_MISE_VERSION" ;;
    self-update) printf '%s\n' "$*" ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$BOOTSTRAP_HOME/.local/bin/mise"
minimum_version=$(run_test_mise config get --global min_version)
HOME="$BOOTSTRAP_HOME" BOOTSTRAP_MISE_VERSION=2026.12.2 sh "$TEST_DIR/packages.sh" >"$TEST_DIR/bootstrap-update"
grep -Fxq "self-update $minimum_version --yes --no-plugins" "$TEST_DIR/bootstrap-update"
HOME="$BOOTSTRAP_HOME" BOOTSTRAP_MISE_VERSION="$minimum_version" sh "$TEST_DIR/packages.sh" >"$TEST_DIR/bootstrap-update"
[ ! -s "$TEST_DIR/bootstrap-update" ]

# mise's former [skills] declarations are removed from existing machines.
mkdir -p "$DEST/.config/mise/conf.d"
printf '%s\n' '[skills]' >"$DEST/.config/mise/conf.d/skills.toml"
chezmoi --config "$CONFIG" --source "$REPO" --working-tree "$REPO" --destination "$DEST" \
    --override-data '{"name":"Test User","email":"test@example.com","proxy":"","brewPrefix":"/opt/homebrew","installPersonalPackages":false}' \
    apply --exclude scripts --force
[ ! -e "$DEST/.config/mise/conf.d/skills.toml" ]

# Every repository named by a Skill declaration is cloned by bootstrap.
cut -d/ -f1 "$TEST_DIR/declared-skills" | sort -u | while IFS= read -r repo; do
    grep -Fq "\"~/.local/share/agent-skills/$repo\" = " "$DEST/.config/mise/config.toml"
done

# Exercise native profile selection without touching the user's mise state.
run_test_mise config --no-header >"$TEST_DIR/work-configs"
if grep -q 'config.personal.toml' "$TEST_DIR/work-configs"; then exit 1; fi
run_test_mise run --dry-run steam:install >"$TEST_DIR/work-steam-plan" 2>&1
if grep -q 'brew-cask:steam' "$TEST_DIR/work-steam-plan"; then exit 1; fi
chezmoi --config "$CONFIG" --source "$REPO" --working-tree "$REPO" \
    --destination "$DEST" --override-data "$INTEL_DATA" apply --exclude scripts --force
run_test_mise config --no-header >"$TEST_DIR/personal-configs"
grep -q 'config.personal.toml' "$TEST_DIR/personal-configs"
cmp "$REPO/machine-setup/dot_config/mise/config.toml" "$DEST/.config/mise/config.toml"
run_test_mise tasks validate >"$TEST_DIR/tasks-validation" 2>&1
run_test_mise run --dry-run vscode:install >"$TEST_DIR/extensions-plan" 2>&1
grep -q -- '--install-extension "golang.go"' "$TEST_DIR/extensions-plan"

# The Chrome declaration protects it from prune. Its environment enables installation.
grep -q '^"brew-cask:google-chrome" = .*env = "chrome-install"' "$DEST/.config/mise/config.toml"
if grep -q '^"brew-cask:google-chrome" =' "$DEST/.config/mise/config.personal.toml"; then exit 1; fi
run_test_mise run --dry-run bootstrap >"$TEST_DIR/bootstrap-plan" 2>&1
grep -q 'mise -E chrome-install bootstrap packages apply brew-cask:google-chrome --yes' "$TEST_DIR/bootstrap-plan"
grep -q 'skills:install' "$TEST_DIR/bootstrap-plan"
grep -q 'skills:local' "$TEST_DIR/bootstrap-plan"
run_test_mise run --dry-run update >"$TEST_DIR/update-plan" 2>&1
grep -q 'mise up --global' "$TEST_DIR/update-plan"
grep -q 'skills:install' "$TEST_DIR/update-plan"
grep -q 'mise bootstrap repos update --yes' "$TEST_DIR/update-plan"
run_test_mise run --dry-run packages:install >"$TEST_DIR/packages-plan" 2>&1
grep -q 'mise -E chrome-install bootstrap packages apply brew-cask:google-chrome --yes' "$TEST_DIR/packages-plan"
run_test_mise run --dry-run packages:upgrade >"$TEST_DIR/upgrade-plan" 2>&1
grep -q 'mise bootstrap packages upgrade --yes' "$TEST_DIR/upgrade-plan"
if grep -q 'google-chrome' "$TEST_DIR/upgrade-plan"; then exit 1; fi

# Steam is personal, and only its install environment activates the declaration.
grep -q '^"brew-cask:steam" = .*env = "steam-install"' "$DEST/.config/mise/config.personal.toml"
steam_install='mise -E personal,steam-install bootstrap packages apply brew-cask:steam --yes'
grep -q "$steam_install" "$TEST_DIR/bootstrap-plan"
grep -q "$steam_install" "$TEST_DIR/packages-plan"
if grep -q 'brew-cask:steam' "$TEST_DIR/upgrade-plan"; then exit 1; fi

# `mise use -g` keeps writing the ordinary global file with a profile selected.
run_test_mise use -g --remove bat >"$TEST_DIR/use-output" 2>&1
if grep -q '^bat = ' "$DEST/.config/mise/config.toml"; then exit 1; fi
cmp "$REPO/machine-setup/dot_config/mise/config.personal.toml" "$DEST/.config/mise/config.personal.toml"
# The same noninteractive apply can replace a shared file after a source update.
printf '\n# source update\n' >>"$REPO/machine-setup/dot_zshrc"
chezmoi --config "$CONFIG" --source "$REPO" --working-tree "$REPO" \
    --destination "$DEST" \
    --override-data '{"name":"Intel User","email":"intel@example.com","proxy":"","brewPrefix":"/usr/local","installPersonalPackages":false}' \
    apply --exclude scripts --force
cmp "$REPO/machine-setup/dot_zshrc" "$DEST/.zshrc"
run_test_mise config --no-header >"$TEST_DIR/work-configs"
if grep -q 'config.personal.toml' "$TEST_DIR/work-configs"; then exit 1; fi
zsh -n "$DEST/.zprofile"
zsh -n "$DEST/.zshrc"
zsh -n "$TEST_DIR/shellenv.zsh"

# Completion initialization loads mise-managed completions, caches the audit,
# and rejects insecure user directories without opening an interactive prompt.
ZSH_TEST_HOME="$TEST_DIR/zsh-home"
mkdir -p "$ZSH_TEST_HOME/.local/share/zsh/zsh-completions/src"
cp "$DEST/.zshrc" "$ZSH_TEST_HOME/.zshrc"
printf '%s\n' '#compdef fixture' >"$ZSH_TEST_HOME/.local/share/zsh/zsh-completions/src/_fixture"
mkdir -p "$ZSH_TEST_HOME/.local/share/zsh/zsh-autosuggestions" \
    "$ZSH_TEST_HOME/.local/share/zsh/zsh-syntax-highlighting"
printf '%s\n' 'typeset -g DOTFILES_AUTOSUGGESTIONS_LOADED=1' \
    >"$ZSH_TEST_HOME/.local/share/zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
# shellcheck disable=SC2016
printf '%s\n' '[[ $DOTFILES_AUTOSUGGESTIONS_LOADED == 1 ]] || exit 1' \
    '[[ ${_comps[fixture]} == _fixture ]] || exit 1' \
    >"$ZSH_TEST_HOME/.local/share/zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

run_test_zsh() {
    HOME="$ZSH_TEST_HOME" \
        ZDOTDIR="$ZSH_TEST_HOME" \
        HOMEBREW_PREFIX="$TEST_DIR/unused-prefix" \
        FPATH=/usr/share/zsh/site-functions:/usr/share/zsh/5.9/functions \
        PATH=/usr/bin:/bin \
        /bin/zsh -d -i -c exit </dev/null 2>&1
}

zsh_output=$(run_test_zsh)
case "$zsh_output" in
    *"Ignoring insecure completion directories:"* | *"Ignore insecure directories"* | *"compinit: initialization aborted"*) exit 1 ;;
esac
[ -e "$ZSH_TEST_HOME/.cache/zsh/zcompaudit.stamp" ]

mkdir "$ZSH_TEST_HOME/.zfunc"
chgrp admin "$ZSH_TEST_HOME/.zfunc"
chmod 775 "$ZSH_TEST_HOME/.zfunc"
zsh_output=$(run_test_zsh)
case "$zsh_output" in
    *"$ZSH_TEST_HOME/.zfunc"*) exit 1 ;;
esac

touch -t 202001010000 "$ZSH_TEST_HOME/.cache/zsh/zcompaudit.stamp"
zsh_output=$(run_test_zsh)
case "$zsh_output" in
    *"Ignoring insecure completion directories:"*"$ZSH_TEST_HOME/.zfunc"*) ;;
    *) exit 1 ;;
esac
case "$zsh_output" in
    *"Ignore insecure directories"* | *"compinit: initialization aborted"*) exit 1 ;;
esac

sh -n "$TEST_DIR/packages.sh"
sh -n "$MISE_SCRIPT"
sh -n "$LOCAL_TASK"
sh -n "$EXTERNAL_TASK"
if command -v shellcheck >/dev/null 2>&1; then
    shellcheck "$TEST_DIR/packages.sh"
    shellcheck "$MISE_SCRIPT"
    shellcheck "$LOCAL_TASK"
    shellcheck "$EXTERNAL_TASK"
fi
