#!/usr/bin/env bash
#
# sync_simplePRLcalculator.sh - keep a local folder in sync with
#                               https://github.com/borlongioffei/simplePRLcalculator
#
#   folder missing or empty  -> clones the repository
#   folder exists, no git    -> links it to GitHub, keeping your files
#                               (first upload: unzip the package, then run this)
#   already a clone          -> commits local changes, pulls (rebase), pushes
#
# Usage: sync_simplePRLcalculator.sh [options] [DIR]
#   DIR      local folder                (default: ~/software/prlBySam)
#   -b NAME  branch                      (default: the current branch, or
#                                         GitHub's default branch)
#   -m MSG   commit message              (default: "Sync from <host>, <date>")
#   -s       use SSH (git@github.com:...) instead of HTTPS; on an existing
#            clone this switches its remote to SSH for good
#   -n       pull only: never commit or push
#   -y       don't ask before committing (e.g. when run from cron)
#   -h       show this help
#
# Run it as your normal user, not as root.

set -euo pipefail

GH_USER="borlongioffei"
GH_REPO="simplePRLcalculator"
HTTPS_URL="https://github.com/${GH_USER}/${GH_REPO}.git"
SSH_URL="git@github.com:${GH_USER}/${GH_REPO}.git"

LOCAL_DIR="${HOME}/software/prlBySam"
BRANCH=""
COMMIT_MSG=""
USE_SSH=0
PULL_ONLY=0
ASSUME_YES=0

# ------------------------------------------------------------------ helpers

if [[ -t 1 ]]; then
    C_B=$'\e[1;34m' C_G=$'\e[1;32m' C_Y=$'\e[1;33m' C_R=$'\e[1;31m' C_N=$'\e[0m'
else
    C_B="" C_G="" C_Y="" C_R="" C_N=""
fi
info() { printf '%s==>%s %s\n' "$C_B" "$C_N" "$*"; }
ok()   { printf '%s==>%s %s\n' "$C_G" "$C_N" "$*"; }
warn() { printf '%sWarning:%s %s\n' "$C_Y" "$C_N" "$*" >&2; }
die()  { printf '%sError:%s %s\n' "$C_R" "$C_N" "$*" >&2; exit 1; }

usage() { sed -n '3,/^$/s/^# \{0,1\}//p' "$0"; }

confirm() {
    if (( ASSUME_YES )); then return 0; fi
    local answer
    read -r -p "$1 [y/N] " answer || return 1
    [[ $answer =~ ^[Yy]([Ee][Ss])?$ ]]
}

# True if a remote URL points to borlongioffei/simplePRLcalculator (HTTPS or SSH).
is_our_repo() {
    local url="${1%/}"
    url="${url%.git}"
    [[ ${url,,} =~ [/:]${GH_USER,,}/${GH_REPO,,}$ ]]
}

# Prints the remote's default branch (e.g. "main"); empty if it has no commits.
remote_default_branch() {
    git ls-remote --symref "$1" HEAD |
        awk '$1 == "ref:" { sub("refs/heads/", "", $2); print $2; exit }'
}

check_identity() {
    if git config user.name >/dev/null && git config user.email >/dev/null; then
        return 0
    fi
    die "git doesn't know who you are yet. Run once:
    git config --global user.name  \"Your Name\"
    git config --global user.email \"you@example.com\""
}

conflict_help() {
    warn "Your changes and the ones on GitHub edit the same lines."
    echo "    Files in conflict:"
    git diff --name-only --diff-filter=U | sed 's/^/        /'
    cat <<'MSG'
    To fix: edit those files (look for <<<<<<< and >>>>>>> markers), then run
        git add <file>...  &&  git rebase --continue
    and run this script again.
    To give up and go back to how things were before the pull:
        git rebase --abort
MSG
}

fetch_origin() {
    info "Fetching from GitHub ..."
    git fetch --prune origin ||
        die "Could not reach GitHub (no network, or the repository is private and you are not logged in)."
}

# ---------------------------------------------------------------- the sync

sync_branch() {
    local upstream="origin/$BRANCH" has_upstream=0
    if git show-ref --verify --quiet "refs/remotes/$upstream"; then
        has_upstream=1
    fi

    # A repository with no commits yet: take GitHub's history, keep the files
    # on disk as local changes, and restore files that exist only on GitHub.
    if ! git rev-parse -q --verify HEAD >/dev/null && (( has_upstream )); then
        git reset -q "$upstream"
        git ls-files -z --deleted | xargs -0 -r git checkout --
    fi
    if (( has_upstream )); then
        git branch -q --set-upstream-to="$upstream"
    fi

    # 1. commit local changes
    if [[ -n $(git status --porcelain) ]]; then
        if (( PULL_ONLY )); then
            info "Local changes found; they stay uncommitted (pull-only mode)."
        else
            info "Local changes:"
            git status --short
            confirm "Commit all of these and push them to GitHub?" ||
                die "Stopped, nothing committed. (Use -n to pull without committing.)"
            check_identity
            git add -A
            git commit -q -m "${COMMIT_MSG:-Sync from ${HOSTNAME:-$(uname -n)}, $(date '+%Y-%m-%d %H:%M')}"
            ok "Committed: $(git log -1 --format='%h %s')"
        fi
    fi

    # 2. bring in what's new on GitHub
    if (( has_upstream )) && git rev-parse -q --verify HEAD >/dev/null; then
        local behind
        behind=$(git rev-list --count "HEAD..$upstream")
        if (( behind > 0 )); then
            info "Pulling $behind new commit(s) from GitHub ..."
            if ! git rebase -q --autostash "$upstream"; then
                conflict_help
                exit 1
            fi
        else
            info "Nothing new on GitHub."
        fi
    fi

    # 3. send local commits to GitHub
    if (( ! PULL_ONLY )) && git rev-parse -q --verify HEAD >/dev/null; then
        local ahead
        if (( has_upstream )); then
            ahead=$(git rev-list --count "$upstream..HEAD")
        else
            ahead=$(git rev-list --count HEAD)
        fi
        if (( ahead > 0 )); then
            info "Pushing $ahead commit(s) to GitHub ..."
            git push -q -u origin "$BRANCH" ||
                die "Push failed (see above). Over HTTPS GitHub wants a personal access token, not your password; alternatively add an SSH key to GitHub and run this script with -s."
        else
            info "Nothing to push."
        fi
    fi

    if git rev-parse -q --verify HEAD >/dev/null; then
        ok "Done. $(git status -sb | sed -n 1p | sed 's/^## //')  -  last commit: $(git log -1 --format='%h %s (%cr)')"
    else
        ok "Done. Nothing to sync yet (no commits locally or on GitHub)."
    fi
}

use_existing_clone() {
    local url
    if url=$(git config --get remote.origin.url); then
        is_our_repo "$url" ||
            die "This clone's origin is $url, not ${GH_USER}/${GH_REPO}. Fix it with:  git remote set-url origin $REPO_URL"
        if (( USE_SSH )) && [[ $url != "$SSH_URL" ]]; then
            info "Switching origin to SSH: $SSH_URL"
            git remote set-url origin "$SSH_URL"
        fi
    else
        info "Adding remote origin -> $REPO_URL"
        git remote add origin "$REPO_URL"
    fi

    local op
    for op in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD; do
        if [[ -e $(git rev-parse --git-path "$op") ]]; then
            die "A git operation is still in progress here ($op). Finish it, or abort it (git rebase --abort / git merge --abort), then run this again."
        fi
    done
    if [[ -n $(git ls-files -u) ]]; then
        die "Some files are still in conflict (git status shows them as UU). Fix them (look for <<<<<<< and >>>>>>> markers), run  git reset -q,  then run this again."
    fi

    local current
    current=$(git symbolic-ref --short -q HEAD) ||
        die "No branch is checked out (detached HEAD). Run e.g.  git checkout main  first."
    BRANCH=${BRANCH:-$current}

    fetch_origin
    if [[ $BRANCH != "$current" ]]; then
        info "Switching to branch $BRANCH"
        git checkout "$BRANCH"
    fi
    sync_branch
}

adopt_folder() {
    [[ ! -e .git ]] ||
        die "$LOCAL_DIR has a .git entry that git doesn't recognise. Move it away and retry."
    warn "$LOCAL_DIR exists but is not a git repository."
    echo "    It will be linked to $REPO_URL."
    echo "    Your files are kept; files that exist only on GitHub are added."
    confirm "Continue?" || die "Stopped, nothing changed."

    local default
    default=$(remote_default_branch "$REPO_URL") ||
        die "Could not reach $REPO_URL (no network, or the repository is private and you are not logged in)."
    BRANCH=${BRANCH:-${default:-main}}

    git init -q
    git symbolic-ref HEAD "refs/heads/$BRANCH"
    git remote add origin "$REPO_URL"
    fetch_origin
    sync_branch
}

# --------------------------------------------------------------------- main

# Everything runs from main(), called on the last line: bash has read the whole
# script before it starts, so a pull that updates this very file is harmless.
main() {
    local opt
    while getopts ":b:m:snyh" opt; do
        case $opt in
            b) BRANCH=$OPTARG ;;
            m) COMMIT_MSG=$OPTARG ;;
            s) USE_SSH=1 ;;
            n) PULL_ONLY=1 ;;
            y) ASSUME_YES=1 ;;
            h) usage; exit 0 ;;
            :) die "Option -$OPTARG needs a value (see -h)." ;;
            *) die "Unknown option -$OPTARG (see -h)." ;;
        esac
    done
    shift $((OPTIND - 1))
    (( $# <= 1 )) || die "Too many arguments (see -h)."
    if (( $# == 1 )); then LOCAL_DIR=$1; fi

    (( EUID != 0 )) ||
        die "Run this as your normal user, not as root (the files would become root's)."
    command -v git >/dev/null ||
        die "git is not installed. Install it as root with:  su - -c \"apt-get install -y git\""
    if [[ -n $BRANCH ]]; then
        git check-ref-format --branch "$BRANCH" >/dev/null 2>&1 || die "'$BRANCH' is not a valid branch name."
    fi

    REPO_URL=$HTTPS_URL
    if (( USE_SSH )); then REPO_URL=$SSH_URL; fi

    # Nothing here yet: just clone.
    if [[ ! -e $LOCAL_DIR ]] || { [[ -d $LOCAL_DIR ]] && [[ -z $(ls -A -- "$LOCAL_DIR") ]]; }; then
        info "Cloning $REPO_URL into $LOCAL_DIR ..."
        local -a clone_args=()
        if [[ -n $BRANCH ]]; then clone_args+=(--branch "$BRANCH"); fi
        git clone -q "${clone_args[@]}" -- "$REPO_URL" "$LOCAL_DIR" ||
            die "Clone failed (see above)."
        ok "Cloned into $LOCAL_DIR"
        exit 0
    fi

    [[ -d $LOCAL_DIR ]] || die "$LOCAL_DIR exists but is not a folder."
    cd -- "$LOCAL_DIR"
    LOCAL_DIR=$(pwd -P)

    local top
    if top=$(git rev-parse --show-toplevel 2>/dev/null); then
        [[ $(cd -- "$top" && pwd -P) == "$LOCAL_DIR" ]] ||
            die "$LOCAL_DIR is a subfolder of another git repository ($top). Point the script at the top folder instead."
        use_existing_clone
    else
        adopt_folder
    fi
}

main "$@"; exit
