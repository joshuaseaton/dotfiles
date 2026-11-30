# shellcheck shell=sh

# POSIX-compliant shell startup shared across machines. It only supplies
# defaults and additions, and never overrides what a machine already sets.
#
# It is meant to be sourced from each of the machine-local startup files that a
# shell might read, above any early return for non-interactive shells:
#
#   . "${HOME}/.dotfiles/shell/sh/rc.sh"

# Startup files chain into one another; only run once per shell.
[ -z "${DOTFILES_RC_SOURCED:-}" ] || return 0
DOTFILES_RC_SOURCED=1

# Everything below defers to Nushell, so there is nothing to do without it.
nu="${HOME}/.cargo/bin/nu"
if [ -x "${nu}" ]; then
    # Set the PATH as configured in Nushell.
    PATH="$("${nu}" --login --commands "\$env.PATH | path expand --no-symlink | str join (char esep)")"
    export PATH

    # Hand an interactive SSH session over to Nushell, attached to the zellij
    # session reserved for SSH logins. When that is left normally, so is this
    # shell; if it cannot be started, this shell carries on as the fallback.
    #
    # The conditions:
    #   - interactive: not scripts or `ssh <host> <command>`
    #   - SSH_TTY: an SSH session that has a terminal
    #   - no ZELLIJ: not already inside the session that this starts, whose
    #     panes inherit SSH_TTY
    #
    # `ssh -t <host> sh` sidesteps this, as that does not read the startup
    # files.
    case "$-" in *i*)
        if [ -n "${SSH_TTY:-}" ] && [ -z "${ZELLIJ:-}" ] &&
            "${nu}" --login --commands zellij-ssh-start; then
            exit
        fi ;;
    esac
fi
unset nu

