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

# Set the PATH as configured in Nushell.
set_path_from_nu () {
    nu="${HOME}/.cargo/bin/nu"
    if [ -f "${nu}" ]; then
        PATH="$("${nu}" --login --commands "do \$env.ENV_CONVERSIONS.PATH.to_string \$env.PATH")"
        export PATH
    fi
    unset nu
}

set_path_from_nu

