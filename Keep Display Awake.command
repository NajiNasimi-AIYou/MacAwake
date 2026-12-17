#!/bin/zsh -f
# Keep Display Awake for macOS
# Double-click for the menu, or run with install, status, or uninstall.
# The only installed file is the per-user LaunchAgent defined below.
# No downloads, password changes, simulated input, or administrator access.

setopt NO_UNSET PIPE_FAIL
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C

readonly label='local.keep-display-awake'
readonly agent_dir="$HOME/Library/LaunchAgents"
readonly plist="$agent_dir/$label.plist"
readonly domain="gui/$EUID"
readonly service="$domain/$label"

usage() {
    print -r -- 'Keep Display Awake for macOS
  Double-click this file to choose an action, or use Terminal.

  "./Keep Display Awake.command" install     Turn on now and at each login
  "./Keep Display Awake.command" status      Check display wake
  "./Keep Display Awake.command" uninstall   Stop and remove this login item

Uses caffeinate -d on battery and AC power. Your Mac may still lock.'
}

# Keep this identical to the original login item so either version can remove it.
write_plist() {
    /bin/cat <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$label</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/caffeinate</string>
        <string>-d</string>
    </array>
    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
    <key>KeepAlive</key>
    <true/>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
PLIST
}

our_file() {
    [[ -f "$plist" && ! -L "$plist" && -O "$plist" ]] &&
        write_plist | /usr/bin/cmp -s - "$plist"
}

loaded() {
    /bin/launchctl print "$service" >/dev/null 2>&1
}

# Never replace a customized file or unload a different job with the same label.
check_ownership() {
    if [[ -e "$plist" || -L "$plist" ]] && ! our_file; then
        print -ru2 -- "A different file already exists at $plist"
        print -u2 'It will be left alone. Check with its owner before continuing.'
        return 1
    fi
    local details
    if details=$(/bin/launchctl print "$service" 2>/dev/null); then
        if [[ ! -f "$plist" ]] || ! SAVED_PLIST="$plist" /usr/bin/awk '
            { sub(/^[[:space:]]+/, "") }
            $0 == "path = " ENVIRON["SAVED_PLIST"] { correct_path = 1 }
            $0 == "program = /usr/bin/caffeinate" { correct_program = 1 }
            END { exit !(correct_path && correct_program) }
        ' <<< "$details"; then
            print -u2 'A running job with this name could not be verified. Nothing changed.'
            return 1
        fi
    fi
    return 0
}

# Only count the power assertion held by this exact job.
display_wake_active() {
    local job_pid
    job_pid=$(/bin/launchctl list | /usr/bin/awk -v name="$label" '$3 == name {print $1}') || return 1
    [[ "$job_pid" == <1-> ]] || return 1
    /usr/bin/pmset -g assertions | /usr/bin/awk -v job="$job_pid" '
        $1 == "pid" && index($2, job "(caffeinate)") == 1 && /PreventUserIdleDisplaySleep/ { active = 1 }
        END { exit !active }'
}

show_status() {
    if [[ ! -f "$plist" ]]; then
        print 'Off. This login item is not installed.'
        return 1
    elif display_wake_active; then
        print 'On. macOS confirms display wake is active. Set to start at each login.'
    else
        print 'Installed, but display wake could not be verified.'
        print 'Run the install option again or check Login Items in System Settings.'
        return 1
    fi
}

install_item() {
    local staged='' created=0
    check_ownership || return 1
    if [[ ! -e "$plist" ]]; then
        /bin/mkdir -p "$agent_dir" || return 1
        staged=$(/usr/bin/mktemp "$agent_dir/.$label.XXXXXXXX") || return 1
        if ! write_plist > "$staged" || ! /usr/bin/plutil -lint -s "$staged" ||
           ! /bin/mv -hn "$staged" "$plist" || [[ -e "$staged" ]]; then
            /bin/rm -f "$staged"
            print -u2 'Could not safely create the login item.'
            return 1
        fi
        created=1
    fi
    our_file || return 1
    if ! loaded; then
        if ! /bin/launchctl bootstrap "$domain" "$plist" && ! loaded; then
            if (( created )) && our_file; then
                /bin/rm "$plist" || return 1
            fi
            print -u2 'macOS could not load the login item. Check Login Items or ask your administrator.'
            return 1
        fi
    elif ! display_wake_active; then
        /bin/launchctl kickstart "$service" || return 1
    fi

    # launchd may return before caffeinate has registered its power assertion.
    local attempt
    for attempt in {1..25}; do
        display_wake_active && break
        /bin/sleep 0.2
    done
    show_status || return 1
    print 'You can close this window. Run this file again to turn it off.'
}

remove_item() {
    check_ownership || return 1
    if [[ ! -e "$plist" ]]; then
        print 'Already off. This login item is not installed.'
        return 0
    fi
    if loaded && ! /bin/launchctl bootout "$service"; then
        print -u2 'Could not stop this login item. Its file was left in place.'
        return 1
    fi
    our_file && /bin/rm "$plist" || return 1
    print 'Off. This login item was removed. Other apps and sleep settings are unchanged.'
}

menu() {
    local choice='' reply='' result=0
    print
    print 'Keep Display Awake for macOS'
    print -r -- '----------------------------'
    check_ownership || return 1
    show_status
    print
    print 'Keeps the display on while idle, even on battery. This uses more power.'
    print 'Your Mac can still lock. Use only where allowed.'
    print
    print '  1   Turn on now and at each login'
    print '  2   Check status'
    print '  3   Turn off and remove the login item'
    print '  Q   Quit without changes'
    print
    read -r 'choice?Choose 1, 2, 3, or Q [Q] ' || return 0
    case "$choice" in
        1) install_item || result=$? ;;
        2) show_status || result=$? ;;
        3) read -r 'reply?Remove Keep Display Awake? [y/N] ' || return 0
           if [[ "$reply" == [yY] || "$reply" == [yY][eE][sS] ]]; then
               remove_item || result=$?
           else
               print 'Nothing changed.'
           fi ;;
        ''|q|Q) print 'Nothing changed.'; return 0 ;;
        *) print -u2 'Unrecognized choice. Nothing changed.'; return 2 ;;
    esac
    if [[ -t 0 && -t 1 ]]; then
        read -r 'reply?Press Return to finish. ' || true
    fi
    return "$result"
}

if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:-menu}" in
    -h|--help|help) usage; exit 0 ;;
    menu|install|status|uninstall) ;;
    *) usage >&2; exit 2 ;;
esac
if [[ "$OSTYPE" != darwin* || ! -x /usr/bin/caffeinate ]]; then
    print -u2 'This script requires macOS with the built-in caffeinate command.'
    exit 1
fi
if (( EUID == 0 )) || ! /bin/launchctl print "$domain" >/dev/null 2>&1; then
    print -u2 'Run from your signed-in Mac desktop as yourself, without sudo.'
    exit 1
fi
case "${1:-menu}" in
    menu) menu ;;
    install) install_item ;;
    status) check_ownership && show_status ;;
    uninstall) remove_item ;;
esac
