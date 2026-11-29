# The zellij session reserved for SSH logins.
const ZELLIJ_SSH_SESSION = "ssh"

# Reattaches to the last detached zellij session, if available.
def zellij-start [] {
    let sessions = ^zellij list-sessions --short
        | complete
        | get stdout
        | lines
        | where $it != $ZELLIJ_SSH_SESSION
    if ($sessions | is-empty) {
        ^zellij
    } else {
        ^zellij attach ($sessions | first)
    }
}

# Attaches to (or creates) the zellij session reserved for SSH logins, so that
# they persist across disconnects without mirroring a local terminal's session.
def zellij-ssh-start [] {
    ^zellij attach --create $ZELLIJ_SSH_SESSION
}
