#!/usr/bin/env bash
# Dev loop for the illogical-impulse (ii) Quickshell config.
#
#   master : ~/.config/hypr/custom/shell-ii   (yours, git-tracked, survives dotfiles updates)
#   live   : ~/.config/quickshell/ii          (read by `qs -c ii`, replaced on updates)
#
# Branches:
#   upstream : snapshots of the ii config as installed by dots-hyprland
#   local    : upstream + your changes (checked out in the working tree)
#
# Usage:
#   shell-dev.sh deploy     copy master -> live (Quickshell auto-reloads on change)
#   shell-dev.sh watch      keep deploying automatically on every save
#   shell-dev.sh save "msg" commit your master changes
#   shell-dev.sh adopt      copy live -> master (after editing the live copy directly)
#   shell-dev.sh rebase     after `git pull && ./install.sh`: snapshot the new
#                           upstream and replay your changes on top of it
#   shell-dev.sh diff       show what differs between master and live
#   shell-dev.sh status     git status + process state
#   shell-dev.sh restart    hard-restart the shell

set -euo pipefail

MASTER="$HOME/.config/hypr/custom/shell-ii"
LIVE="$HOME/.config/quickshell/ii"
SHELL_QML="$LIVE/shell.qml"
GIT=(git -C "$MASTER" -c user.email=rohith@local -c user.name=rohith)

deploy() {
    rsync -a --delete --exclude '.git' "$MASTER/" "$LIVE/"
    echo "deployed $(date +%H:%M:%S)  master -> live"
}

watch() {
    echo "watching $MASTER (Ctrl+C to stop)"
    local last=""
    while true; do
        local now
        now=$(find "$MASTER" -path "$MASTER/.git" -prune -o -type f -printf '%T@ %s %p\n' | md5sum)
        if [[ "$now" != "$last" ]]; then
            [[ -n "$last" ]] && deploy
            last="$now"
        fi
        sleep 0.4
    done
}

die() {
    echo "error: $*" >&2
    exit 1
}

rebase() {
    [ -f "$LIVE/shell.qml" ] || die "no installed shell at $LIVE (run the installer first)"
    "${GIT[@]}" diff --quiet && "${GIT[@]}" diff --cached --quiet \
        || die "commit your changes first: shell-dev.sh save \"...\""

    echo ">> snapshotting installed upstream on branch 'upstream'"
    "${GIT[@]}" checkout -q upstream
    rsync -a --delete --exclude '.git' "$LIVE/" "$MASTER/"
    if "${GIT[@]}" diff --quiet && "${GIT[@]}" diff --cached --quiet; then
        echo "   upstream unchanged"
    else
        "${GIT[@]}" add -A
        "${GIT[@]}" commit -qm "upstream snapshot $(date +%F)"
        echo "   snapshot committed"
    fi

    echo ">> replaying your changes on top of upstream"
    "${GIT[@]}" checkout -q local
    if ! "${GIT[@]}" rebase upstream; then
        echo
        echo "Conflicts (usually Config.qml / SidebarLeftContent.qml /"
        echo "ToolbarTabBar.qml / SidebarLeft.qml). Resolve them, then run:"
        echo "  git -C \"$MASTER\" add -A && git -C \"$MASTER\" rebase --continue"
        echo "  $0 deploy"
        echo "Give up with: git -C \"$MASTER\" rebase --abort"
        exit 1
    fi
    deploy
    "${GIT[@]}" --no-pager log --oneline -3
}

case "${1:-}" in
    deploy) deploy ;;
    watch) watch ;;
    save)
        msg="${2:-local change $(date +%F\ %H:%M:%S)}"
        "${GIT[@]}" add -A
        "${GIT[@]}" commit -qm "$msg" || echo "nothing to commit"
        "${GIT[@]}" --no-pager log --oneline -3 ;;
    adopt)
        rsync -a --delete --exclude '.git' "$LIVE/" "$MASTER/"
        echo "adopted live -> master; review with: shell-dev.sh status" ;;
    rebase) rebase ;;
    diff)
        diff -rq --exclude .git "$MASTER" "$LIVE" || true ;;
    status)
        "${GIT[@]}" status --short
        pgrep -af "qs -c ii" || echo "shell NOT running" ;;
    restart)
        # Quickshell rewrites its process title and its crash handler can leave
        # detached instances behind, so match the binary instead of the cmdline.
        #
        # QtWebEngine spawns its own processes (zygote -> renderer/utility). The
        # renderer is not marked with --application-name=quickshell, but it is a
        # descendant of the shell, so collect the whole tree first; otherwise
        # renderers reparent to init and keep hundreds of MB allocated.
        declare -a victims=()
        collect_tree() {
            local pid="$1" child
            for child in $(pgrep -P "$pid" 2>/dev/null); do
                collect_tree "$child"
                victims+=("$child")
            done
        }
        for p in $(pgrep -x quickshell; pgrep -x qs); do
            [[ "$(ps -o stat= -p "$p" 2>/dev/null)" == Z* ]] && continue
            [[ "$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null)" == *" -p "* ]] && continue
            collect_tree "$p"
            victims+=("$p")
        done
        for p in "${victims[@]+"${victims[@]}"}"; do
            [[ "$(ps -o stat= -p "$p" 2>/dev/null)" == Z* ]] && continue
            [[ "$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null)" == *"/usr/lib/qt6/QtWebEngineProcess"* ]] && [[ "$p" -ne $$ ]] && { kill -9 "$p" 2>/dev/null || true; continue; }
            kill "$p" 2>/dev/null || true
        done
        sleep 0.5
        # Belt and braces: any WebEngine process still alive now is an orphan.
        pkill -9 -f 'QtWebEngineProcess.*--application-name=quickshell' 2>/dev/null || true
        for p in $(pgrep -f '^/usr/lib/qt6/QtWebEngineProcess'); do
            [[ "$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')" == "1" ]] && kill -9 "$p" 2>/dev/null || true
        done
        sleep 0.3
        setsid qs -c ii >/tmp/qs-ii.log 2>&1 &
        sleep 0.5
        pgrep -af "qs -c ii" && echo "restarted (log: /tmp/qs-ii.log)" ;;
    *)
        sed -n '2,20p' "$0"; exit 1 ;;
esac
