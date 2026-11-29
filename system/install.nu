use log.nu

cd $env.FILE_PWD

# ssh/defaults.conf only takes effect if the machine-local SSH config includes
# it.
let ssh_config = [$env.HOME .ssh config] | path join
let ssh_defaults_included = ($ssh_config | path exists) and (
    open --raw $ssh_config |
        lines |
        any { |line| $line =~ '(?i)^\s*include\s.*config\.d/' }
)
if not $ssh_defaults_included {
    log warning $"SSH defaults not in effect: add `Include config.d/*.conf` as the last line of ($ssh_config)"
}

run ([ $nu.os-info.name install.nu ] | path join)
