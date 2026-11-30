use std/log

# Symlinks $source to $target.
@example "Link a file into place" "file symlink ~/.dotfiles/vcs/git/config ~/.config/git/config"
export def symlink [source: path, target: path]: nothing -> nothing {
    if not ($source | path exists) {
        log error $"Symlink source ($source) does not exist"
        return
    }
    let do_link = not ($target | path exists) or (
        (ls --long --directory $target | get 0.target) != $source
    )
    if $do_link {
        mkdir ($target | path dirname)
        ^ln -sf $source $target
        log info $"Linked: ($source) -> ($target)"
    }
}

# A nushell `stat` wrapper.
@example "Show the metadata of the home directory" "file stat ~"
export def stat [source: path]: nothing -> oneof<record, nothing> {
    if not ($source | path exists) {
        log error $"Source ($source) does not exist"
        return
    }
    let info = match $nu.os-info.name {
        macos => {
            ^stat -f `{
                size: %Uz,
                perms: %Up,
                user: %Su,
                group: %Sg,
                accessed: %a,
                modified: %m,
                device: %Sd,
            }` $source
        }
        linux => {
            ^stat -c `{
                size: %s,
                perms: 0x%f,
                user: %U,
                group: %G,
                accessed: %X,
                modified: %Y,
                device: "%t:%T",
            }` $source
        }
    } | from nuon

    {
        size: ($info.size | into filesize),
        user: $info.user,
        group: $info.group,
        mode: {
            user: (perms ($info.perms | bits shr 6)),
            group: (perms ($info.perms | bits shr 3)),
            others: (perms $info.perms),
        },
        accessed: ($info.accessed | into datetime --format "%s"),
        modified: ($info.modified | into datetime --format "%s"),
        device: $info.device,
    }
}

def perms [raw: int]: nothing -> string {
    [
        {mask: 0b100, perm: "r"},
        {mask: 0b010, perm: "w"},
        {mask: 0b001, perm: "x"},
    ] | reduce --fold "" {|it, acc|
        if ($raw | bits and $it.mask) != 0 { $acc + $it.perm } else { $acc }
    }
}
