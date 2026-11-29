use log.nu

# sh/rc.sh only takes effect in shells whose startup files source it. Check
# each startup file that is present, whichever shell is in use today.
const hook = '. "${HOME}/.dotfiles/shell/sh/rc.sh"'

[.bashrc .bash_profile .profile .zshrc] |
    each { |name| [$env.HOME $name] | path join } |
    where { |rc| $rc | path exists } |
    where { |rc|
        open --raw $rc |
            lines |
            all { |line| ($line | str trim) != $hook }
    } |
    each { |rc| log warning $"Shell startup not in effect for ($rc): add `($hook)`" } |
    ignore
