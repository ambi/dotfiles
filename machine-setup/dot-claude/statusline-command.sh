#!/bin/sh
cwd=$(jq -r '.cwd')

git_here() {
    git -C "$cwd" --no-optional-locks "$@" 2>/dev/null
}

branch=
branch_oid=
staged=false
unstaged=false
if status=$(git_here status --porcelain=v2 --branch --no-ahead-behind --no-renames --untracked-files=no); then
    while IFS=' ' read -r record field value _; do
        case "$record $field" in
            '# branch.head') branch=$value ;;
            '# branch.oid') branch_oid=$value ;;
            '1 '*|'2 '*)
                case "$field" in [!.]?) staged=true ;; esac
                case "$field" in ?[!.]) unstaged=true ;; esac
                ;;
            'u '*) staged=true; unstaged=true ;;
        esac
    done <<EOF
$status
EOF
    if [ "$branch_oid" = '(initial)' ] || [ "$branch" = '(detached)' ]; then
        branch=HEAD
    fi
else
    # A bare repository can have a HEAD even though git status cannot run.
    branch=$(git_here rev-parse --abbrev-ref HEAD)
    if [ -n "$branch" ]; then
        git_here diff --cached --quiet || staged=true
        git_here diff --quiet || unstaged=true
    fi
fi

printf '\033[1m%s\033[0m' "$cwd"
if [ -n "$branch" ]; then
    printf ' \033[32m'
    [ "$staged" = false ] || printf '\033[33m!'
    [ "$unstaged" = false ] || printf '\033[31m+'
    printf '\033[32m[%s]\033[0m' "$branch"
fi
