#!/bin/sh
set -eu

SOURCE_REPO=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
TEST_DIR=$(CDPATH='' cd -- "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TEST_DIR"' EXIT

# Completion initialization loads mise-managed completions, caches the audit,
# and rejects insecure user directories without opening an interactive prompt.
ZSH_TEST_HOME="$TEST_DIR/zsh-home"
mkdir -p "$ZSH_TEST_HOME/.local/share/zsh/zsh-completions/src"
cp "$SOURCE_REPO/machine-setup/dot-zshrc" "$ZSH_TEST_HOME/.zshrc"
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
