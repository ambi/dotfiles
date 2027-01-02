#!/bin/sh
set -eu

SOURCE_REPO=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
TEST_DIR=$(CDPATH='' cd -- "$(mktemp -d)" && pwd -P)
REPO="$TEST_DIR/source"
DEST="$TEST_DIR/home"
trap 'rm -rf "$TEST_DIR"' EXIT

mkdir -p "$REPO" "$DEST" "$TEST_DIR/bin"

# Report a chosen macOS version to the templates.
cat >"$TEST_DIR/bin/sw_vers" <<'EOS'
#!/bin/sh
cat "$(dirname "$0")/../macos-version"
EOS
chmod +x "$TEST_DIR/bin/sw_vers"
printf '%s\n' 26.9 >"$TEST_DIR/macos-version"
cp -R "$SOURCE_REPO/machine-setup" "$SOURCE_REPO/mise.toml" "$REPO"

# Run mise in the source copy with every path outside the real home directory.
run_test_mise() {
    env -u MISE_ENV -u MISE_YES \
        HOME="$DEST" \
        PATH="$TEST_DIR/bin:$PATH" \
        MISE_CONFIG_DIR="$DEST/.config/mise" \
        MISE_STATE_DIR="$TEST_DIR/mise-state" \
        MISE_DATA_DIR="$TEST_DIR/mise-data" \
        MISE_CACHE_DIR="$TEST_DIR/mise-cache" \
        MISE_CEILING_PATHS="$TEST_DIR" \
        MISE_TRUSTED_CONFIG_PATHS="$REPO" \
        MISE_OFFLINE=true \
        MISE_TASK_RUN_AUTO_INSTALL=false \
        MISE_TASK_SHOW_FULL_CMD=true \
        mise -C "$REPO" "$@"
}

run_logged() {
    run_test_mise "$@" >"$TEST_DIR/log" 2>&1 || {
        cat "$TEST_DIR/log" >&2
        return 1
    }
}

# mise expands the tilde itself.
# shellcheck disable=SC2088
MISE_CONFIG_TARGET='~/.config/mise'

# The same two steps as the apply task, without packages, repositories, or tools.
apply_dotfiles() {
    run_logged dot apply "$MISE_CONFIG_TARGET" --yes
    run_logged bootstrap --only dotfiles --yes
}

# Reproduce files left by the chezmoi-based version of this repository.
mkdir -p "$DEST/.agents/skills/external" \
    "$DEST/.config/mise/tasks/skills" "$DEST/.local/bin"
ln -s "$REPO/link/.zshrc" "$DEST/.zshrc"
printf '%s\n' external >"$DEST/.agents/skills/external/SKILL.md"
printf '%s\n' 'env = []' >"$DEST/.config/mise/miserc.toml"
for legacy in .config/mise/tasks/skills/install .local/bin/dotfiles-diff; do
    printf '%s\n' '#!/bin/sh' >"$DEST/$legacy"
done

# Local extension files belong to the user.
printf '%s\n' '# local zprofile' >"$DEST/.zprofile.local"
printf '%s\n' '# local zshrc' >"$DEST/.zshrc.local"
printf '%s\n' '# local gitconfig' >"$DEST/.gitconfig.local"

# Claude Code writes its own keys to the settings file that receives the shared ones.
CLAUDE_SETTINGS="$DEST/.claude/settings.json"
mkdir -p "$DEST/.claude"
printf '%s\n' '{' '  "model": "opus",' '  "attribution": {' '    "sessionUrl": false' '  }' '}' >"$CLAUDE_SETTINGS"

# The global configuration deploys first, before any Skill repository exists.
run_test_mise vars dotfiles_name='Test User' dotfiles_email=test@example.com >/dev/null
# The optional proxy prompt needs a nonempty default that deploys without a proxy.
[ "$(run_test_mise vars dotfiles_proxy)" = none ]
run_logged dot apply "$MISE_CONFIG_TARGET" --yes
cmp "$REPO/machine-setup/dot-config/mise/config.toml" "$DEST/.config/mise/config.toml"
[ ! -e "$DEST/.gitconfig" ]

# Bootstrap clones the repositories before it links Skills; stand in for the clones.
skill_repos="$DEST/.local/share/agent-skills"
sed -n 's|^"~/.agents/skills/.*source = "\([^"]*\)".*|\1|p' "$DEST/.config/mise/config.toml" >"$TEST_DIR/declared-skills"
[ -s "$TEST_DIR/declared-skills" ]
while IFS= read -r skill; do
    mkdir -p "$skill_repos/$skill"
    printf '%s\n' "$skill" >"$skill_repos/$skill/SKILL.md"
done <"$TEST_DIR/declared-skills"
cut -d/ -f1 "$TEST_DIR/declared-skills" | sort -u | while IFS= read -r repo; do
    grep -Fq "\"~/.local/share/agent-skills/$repo\" = " "$DEST/.config/mise/config.toml"
done
apply_dotfiles

# Shared files are regular copies, and leftovers from that version are gone.
for target in zprofile zshrc gitconfig; do
    [ ! -L "$DEST/.$target" ]
    cmp "$REPO/machine-setup/dot-$target" "$DEST/.$target"
done
for legacy in .config/mise/miserc.toml .config/mise/tasks/skills/install .local/bin/dotfiles-diff; do
    [ ! -e "$DEST/$legacy" ]
done
[ "$DEST/.claude/skills" -ef "$DEST/.agents/skills" ]
[ "$DEST/.codex/AGENTS.md" -ef "$DEST/.agents/AGENTS.md" ]
[ -x "$DEST/.claude/statusline-command.sh" ]
[ -x "$DEST/.config/mise/tasks/disk/clean" ]

# Shared Claude Code settings merge into the file and leave its other keys alone.
jq -e '. == {model: "opus", attribution: {sessionUrl: false, commit: "", pr: ""}}' "$CLAUDE_SETTINGS" >/dev/null

if find "$DEST" -name '*.tera' -o -name 'dot-*' | grep -q .; then exit 1; fi
VSCODE_SETTINGS="$DEST/Library/Application Support/Code/User/settings.json"
if [ "$(uname -s)" = Darwin ]; then
    cmp "$REPO/machine-setup/Library/Application Support/Code/User/settings.json" "$VSCODE_SETTINGS"
else
    [ ! -e "$DEST/Library" ]
fi

# macOS 27 or newer gets Hammerspoon 2 and its configuration; earlier versions get Rectangle.
WINDOW_MANAGER_TOML="$DEST/.config/mise/conf.d/window-manager.toml"
HAMMERSPOON_INIT="$DEST/.config/Hammerspoon2/init.js"
HAMMERSPOON_SOURCE="$REPO/machine-setup/dot-config/Hammerspoon2/init.js"
if [ "$(uname -s)" = Darwin ]; then
    grep -q '^"brew-cask:rectangle" = ' "$WINDOW_MANAGER_TOML"
    if grep -qi hammerspoon2 "$WINDOW_MANAGER_TOML"; then exit 1; fi
fi
[ ! -e "$DEST/.config/Hammerspoon2" ]
printf '%s\n' 27.0 >"$TEST_DIR/macos-version"
apply_dotfiles
if [ "$(uname -s)" = Darwin ]; then
    grep -q '^"brew-cask:hammerspoon/tap/hammerspoon2" = ' "$WINDOW_MANAGER_TOML"
    if grep -q 'brew-cask:rectangle' "$WINDOW_MANAGER_TOML"; then exit 1; fi
    cmp "$HAMMERSPOON_SOURCE" "$HAMMERSPOON_INIT"
else
    [ ! -e "$WINDOW_MANAGER_TOML" ]
    [ ! -e "$DEST/.config/Hammerspoon2" ]
fi

# Git accepts the generated include and resolves shared defaults through it.
git_config() { HOME="$DEST" git config --global --includes --get "$1"; }
[ "$(git_config user.name)" = "Test User" ]
[ "$(git_config user.email)" = "test@example.com" ]
[ "$(git_config ghq.root)" = "$DEST/src" ]
[ "$(git_config fetch.prune)" = true ]
[ "$(git_config merge.conflictStyle)" = zdiff3 ]
[ "$(git_config push.autoSetupRemote)" = true ]
if git_config http.proxy; then exit 1; fi
if grep -q 'proxy=' "$DEST/.config/dotfiles/shellenv.zsh"; then exit 1; fi

# Declared Skills link to their repositories; other Skills stay.
[ "$(cat "$DEST/.claude/skills/ax/SKILL.md")" = ax/skills/ax ]
[ "$(cat "$DEST/.claude/skills/tdd/SKILL.md")" = mattpocock-skills/skills/engineering/tdd ]
[ "$(cat "$DEST/.agents/skills/external/SKILL.md")" = external ]

# A second apply has nothing to do.
run_logged dot status --missing
run_logged dot apply
grep -q 'all files are applied' "$TEST_DIR/log"

# Local extension files survive every apply.
[ "$(cat "$DEST/.zprofile.local")" = '# local zprofile' ]
[ "$(cat "$DEST/.zshrc.local")" = '# local zshrc' ]
[ "$(cat "$DEST/.gitconfig.local")" = '# local gitconfig' ]
grep -q '.zshrc.local' "$DEST/.zshrc"
grep -q '.zprofile.local' "$DEST/.zprofile"
grep -q 'path = .gitconfig.local' "$DEST/.gitconfig"

# An edit to a deployed file is drift, is not silently overwritten, and can be imported.
printf '\n# local edit\n' >>"$DEST/.zshrc"
printf '\n# local edit\n' >>"$DEST/.config/mise/config.toml"
if [ "$(uname -s)" = Darwin ]; then
    printf '\n// local edit\n' >>"$VSCODE_SETTINGS"
    printf '\n// local edit\n' >>"$HAMMERSPOON_INIT"
fi
if run_test_mise dot status --missing >/dev/null 2>&1; then exit 1; fi
if run_test_mise dot apply </dev/null >"$TEST_DIR/log" 2>&1; then exit 1; fi
grep -q '# local edit' "$DEST/.zshrc"
run_logged dot add --changed --yes
cmp "$REPO/machine-setup/dot-zshrc" "$DEST/.zshrc"
grep -q '# local edit' "$REPO/machine-setup/dot-zshrc"
grep -q '# local edit' "$REPO/machine-setup/dot-config/mise/config.toml"
cmp "$SOURCE_REPO/machine-setup/dot-claude/settings.json" "$REPO/machine-setup/dot-claude/settings.json"
if [ "$(uname -s)" = Darwin ]; then
    grep -q '// local edit' "$REPO/machine-setup/Library/Application Support/Code/User/settings.json"
    grep -q '// local edit' "$HAMMERSPOON_SOURCE"
fi
run_logged dot status --missing

# A source update replaces an unedited deployed file.
printf '\n# source update\n' >>"$REPO/machine-setup/dot-zshrc"
apply_dotfiles
cmp "$REPO/machine-setup/dot-zshrc" "$DEST/.zshrc"

# A Skill that is no longer declared is reported, and pruning removes only its link.
sed '/skills\/tdd"/d' "$REPO/machine-setup/dot-config/mise/config.toml" >"$TEST_DIR/config.toml"
cp "$TEST_DIR/config.toml" "$REPO/machine-setup/dot-config/mise/config.toml"
apply_dotfiles
run_logged dot status
grep 'skills/tdd' "$TEST_DIR/log" | grep -q orphaned
run_logged dot apply --prune --yes
[ ! -L "$DEST/.agents/skills/tdd" ]
[ -f "$skill_repos/mattpocock-skills/skills/engineering/tdd/SKILL.md" ]
[ -L "$DEST/.agents/skills/ax" ]
[ "$(cat "$DEST/.agents/skills/external/SKILL.md")" = external ]

# A Skill moved or removed upstream is drift, and a real directory at a declared name is kept.
mv "$skill_repos/ax/skills/ax" "$skill_repos/ax/skills/moved"
if run_test_mise dot status --missing >/dev/null 2>&1; then exit 1; fi
mv "$skill_repos/ax/skills/moved" "$skill_repos/ax/skills/ax"
rm "$DEST/.agents/skills/ax"
mkdir "$DEST/.agents/skills/ax"
printf '%s\n' mine >"$DEST/.agents/skills/ax/SKILL.md"
if run_test_mise dot apply --yes >/dev/null 2>&1; then exit 1; fi
[ "$(cat "$DEST/.agents/skills/ax/SKILL.md")" = mine ]
rm -r "$DEST/.agents/skills/ax"

# Proxy and prefix values reach the generated fragments.
run_test_mise vars dotfiles_proxy=http://proxy.example:8080 dotfiles_brew_prefix=/usr/local >/dev/null
apply_dotfiles
[ "$(git_config http.proxy)" = http://proxy.example:8080 ]
grep -q '/usr/local/bin/brew.*shellenv' "$DEST/.config/dotfiles/shellenv.zsh"
grep -q '^export https_proxy="http://proxy.example:8080"' "$DEST/.config/dotfiles/shellenv.zsh"
zsh -n "$DEST/.zprofile"
zsh -n "$DEST/.zshrc"
zsh -n "$DEST/.config/dotfiles/shellenv.zsh"

# The default answer also clears a previously configured proxy.
run_test_mise vars dotfiles_proxy=none >/dev/null
apply_dotfiles
if git_config http.proxy; then exit 1; fi
if grep -q 'proxy=' "$DEST/.config/dotfiles/shellenv.zsh"; then exit 1; fi

# The apply task deploys the global configuration before the full bootstrap.
run_logged run --dry-run apply
awk '/mise dot apply .*\.config\/mise/ { first = NR } /mise bootstrap/ { second = NR } END { exit !(first && first < second) }' "$TEST_DIR/log"

# The personal profile is off by default and is remembered per machine.
run_logged config --no-header
if grep -q 'config.personal.toml' "$TEST_DIR/log"; then exit 1; fi
run_logged -E personal bootstrap --save-env --only dotfiles --yes
run_logged config --no-header
grep -q 'config.personal.toml' "$TEST_DIR/log"
apply_dotfiles
run_logged config --no-header
grep -q 'config.personal.toml' "$TEST_DIR/log"
run_logged tasks validate

# Chrome and Steam are installed separately, including on personal machines.
if grep -Eq 'brew-cask:(google-chrome|steam)|(chrome|steam):install' \
    "$DEST/.config/mise/config.toml" "$DEST/.config/mise/config.personal.toml"; then exit 1; fi
run_logged run --dry-run packages:install
grep -Fq 'mise bootstrap packages apply --yes' "$TEST_DIR/log"
run_logged run --dry-run packages:upgrade
grep -q 'mise bootstrap packages upgrade --yes' "$TEST_DIR/log"
run_logged run --dry-run update
grep -q 'mise self-update --yes --no-plugins' "$TEST_DIR/log"
grep -q 'mise up --global' "$TEST_DIR/log"
grep -q 'mise bootstrap repos update --yes' "$TEST_DIR/log"

# `mise use -g` keeps writing the ordinary global file with a profile selected.
run_logged use -g --remove bat
if grep -q '^bat = ' "$DEST/.config/mise/config.toml"; then exit 1; fi
cmp "$REPO/machine-setup/dot-config/mise/config.personal.toml" "$DEST/.config/mise/config.personal.toml"
