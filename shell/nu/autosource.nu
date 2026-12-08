# The OS-agnostic, custom module imports, completions, and aliases that would be
# handy to have always present in a terminal context. This file is symlinked by
# install.nu (per shell/links.json) into a user autoload directory.

#
# Imports
#

use boc.nu
use brew.nu
use cargo.nu
use clipboard.nu
use df.nu
use dict.nu
use file.nu
use git.nu *  # See the module for why this is a glob import.
use go.nu
use into.nu
use pipx.nu

# Import Ghostty's shell integration (its `ssh` and `sudo` wrappers) in shells
# where it was autoloaded but not imported: Ghostty only imports it into the
# shell it launches itself and not into, say, zellij panes.
#
# The import has to be conditional, since the module does not exist outside of
# Ghostty, and decided at parse time, since that is when `use` is resolved;
# `use null` is a no-op.
const ghostty_autoloaded = true in (
    $nu.vendor-autoload-dirs | path parse | path join ghostty.nu | path exists
)
const ghostty_module = if $ghostty_autoloaded { "ghostty" } else { null }
use $ghostty_module *

#
# Aliases
#

alias cat = ^bat
alias make = ^compiledb make  # Autogenerate a compile_commands.json
alias stat = file stat
