# The main installation entrypoint.

use file.nu

cd $env.FILE_PWD

# Linked configuration files.
for dir in [ "editors" "shell" "system" "terminal" "third_party" "toolchain" "vcs" ] {
    let links = open ($dir | path join links.json)
        | default $nu.os-info.name os
        | where os == $nu.os-info.name
    for link in $links {
        let source = [$nu.home-dir .dotfiles $dir $link.source] | path join | path expand
        let target = [$nu.home-dir $link.target] | path join
        mkdir ($target | path dirname)
        file symlink $source $target
    }
}

# Program installations first, as other parts of the installation might
# reasonably rely on those (e.g., editor extensions on editors).
run ([installs install.nu] | path join)
run ([editors install.nu] | path join)
run ([shell install.nu] | path join)
run ([system install.nu] | path join)
