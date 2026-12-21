# Git operations via fzf.
#
# The commands are named in full (e.g., "git log") and are to be imported with
# `use git.nu *`: the external completer is given the name of the command as
# defined, and so would not see the "git" of a `log` imported as `git log`.

const GIT_FZF_OPTS = [
    --no-info
    --preview-window noinfo
    --bind "enter:accept"
    --bind "alt-.:ignore"
    --bind "alt-o:ignore"
]

# `git log` with a nice fzf view of commits when executed without options;
# revisions and `--`-separated paths are passed along. Enter opens the commit in
# a full-width pager that leaves the mouse to the terminal, so that its text can
# be selected.
@complete external
export def --wrapped "git log" [...args] {
    if ($args | any {|arg| $arg starts-with "-" and $arg != "--" }) {
        ^git log ...$args
        return
    }

    # The pager's output is sent to the terminal explicitly, since fzf's own
    # output is piped.
    let show = "^git show --stat --patch --color=always {1} | ^less --RAW-CONTROL-CHARS out> /dev/tty"
    ^git log --pretty=format:"%h %an %s" --no-merges -100 ...$args
    | (
        ^fzf ...$GIT_FZF_OPTS
        --no-sort
        --bind "start:change-prompt(log ❯ )"
        --bind $"enter:execute\(($show)\)"
        --preview "git show --stat --patch --color=always {1}"
    )
    | ignore
}

# `git stash` with a nice fzf view of stashes when executed with only "list".
@complete external
export def --wrapped "git stash" [...args] {
    if ($args != [list]) {
        ^git stash ...$args
        return
    }
    let line = ^git stash list --format="%gd %s"
        | (
            ^fzf ...$GIT_FZF_OPTS
            --bind "start:change-prompt(stash ❯ )"
            --preview "git stash show --patch --color=always {1}"
        )
        | str trim
    if ($line | is-not-empty) {
        let stash = $line | split row " " | first
        commandline edit --append $stash
    }
}

# The working tree status, parsed from `git status --porcelain=v2`.
#
# Each entry has
# - kind: one of "changed", "unmerged", or "untracked";
# - xy: the two-character status, X for the index and Y for the working tree,
#   with "." for unmodified and "??" for untracked;
# - path: the path relative to the repository root;
# - orig: the original path of a rename or copy, and empty otherwise.
def parse-status []: nothing -> record {
    let result = ^git status --porcelain=v2 --branch --show-stash -z | complete
    if $result.exit_code != 0 {
        error make --unspanned {msg: ($result.stderr | str trim)}
    }

    # Every record is NUL-terminated, and that of a rename or copy is followed
    # by a second one giving the original path.
    let fields = $result.stdout | split row (char nul) | where { is-not-empty }
    mut headers = {}
    mut entries = []
    mut i = 0
    while $i < ($fields | length) {
        let field = $fields | get $i
        $i += 1
        match ($field | str substring 0..0) {
            "#" => {
                let [_, $key, $value] = $field | split row " " --number 3
                $headers = $headers | insert $key $value
            }
            "1" => {
                let [_, $xy, .., $path] = $field | split row " " --number 9
                $entries ++= [{kind: changed, xy: $xy, path: $path, orig: ""}]
            }
            "2" => {
                let [_, $xy, .., $path] = $field | split row " " --number 10
                $entries ++= [{kind: changed, xy: $xy, path: $path, orig: ($fields | get $i)}]
                $i += 1
            }
            "u" => {
                let [_, $xy, .., $path] = $field | split row " " --number 11
                $entries ++= [{kind: unmerged, xy: $xy, path: $path, orig: ""}]
            }
            "?" => {
                $entries ++= [{kind: untracked, xy: "??", path: ($field | str substring 2..), orig: ""}]
            }
            _ => {}
        }
    }

    # `branch.ab` is absent when there is no upstream or it is gone.
    let [$ahead, $behind] = $headers | get --optional "branch.ab" | default "+0 -0" | split row " "
    {
        head: ($headers | get "branch.head")
        oid: ($headers | get "branch.oid")
        upstream: ($headers | get --optional "branch.upstream" | default "")
        ahead: ($ahead | str substring 1.. | into int)
        behind: ($behind | str substring 1.. | into int)
        stash: ($headers | get --optional "stash" | default "0" | into int)
        entries: $entries
    }
}

# A description of the operation in progress (e.g., a rebase or a merge), and
# empty if there is none.
def operation-in-progress []: nothing -> string {
    let names = [rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG]
    let paths = ^git rev-parse ...($names | each { [--git-path $in] } | flatten) | lines
    let state = $names | zip $paths | into record

    if ($state.rebase-merge | path exists) {
        let dir = $state.rebase-merge
        let head_name = open ([$dir head-name] | path join) | str trim | str replace "refs/heads/" ""
        let onto = open ([$dir onto] | path join) | str trim | ^git log -1 --format="%h \"%s\"" $in | str trim
        let done = open ([$dir done] | path join) | lines | compact --empty | length
        let todo = open ([$dir git-rebase-todo] | path join) | lines | where { not ($in | str starts-with "#") and ($in | is-not-empty) } | length
        $"rebasing ($head_name) onto ($onto) \(($done)/($done + $todo)\)"
    } else if ($state.rebase-apply | path exists) {
        let dir = $state.rebase-apply
        let next = open ([$dir next] | path join) | str trim
        let last = open ([$dir last] | path join) | str trim
        let verb = if ([$dir applying] | path join | path exists) { "applying patches" } else { "rebasing" }
        $"($verb) \(($next)/($last)\)"
    } else if ($state.MERGE_HEAD | path exists) {
        "merging"
    } else if ($state.CHERRY_PICK_HEAD | path exists) {
        "cherry-picking"
    } else if ($state.REVERT_HEAD | path exists) {
        "reverting"
    } else if ($state.BISECT_LOG | path exists) {
        "bisecting"
    } else {
        ""
    }
}

# The pastel colors of the git config, as escape sequences.
const RED = (ansi --escape {fg: "#ffb3b3"})
const GREEN = (ansi --escape {fg: "#b8e6b8"})
const BLUE = (ansi --escape {fg: "#b3d9ff"})

# A one-line summary of the branch, its upstream, the stash, and any operation
# in progress.
def status-summary [status: record]: nothing -> string {
    let reset = ansi reset
    let dim = ansi attr_dimmed
    let operation = operation-in-progress
    let detached = $status.head == "(detached)"
    let head = if $detached {
        $"detached at ($status.oid | str substring 0..<7)"
    } else {
        $status.head
    }
    let branch = [
        $"($BLUE)($head)($reset)"
        ...(if ($status.upstream | is-empty) { [] } else {
            [$"($dim)→($reset)" $"($RED)($status.upstream)($reset)"]
        })
        ...(if $status.ahead > 0 { [$"↑($status.ahead)"] } else { [] })
        ...(if $status.behind > 0 { [$"↓($status.behind)"] } else { [] })
    ] | str join " "
    [
        # A detached HEAD is implied by most operations in progress.
        ...(if $detached and ($operation | is-not-empty) { [] } else { [$branch] })
        ...(if $status.stash > 0 { [$"stash ($status.stash)"] } else { [] })
        ...(if ($operation | is-empty) { [] } else { [$"(ansi attr_bold)($operation)($reset)"] })
    ] | str join $" ($dim)·($reset) "
}

# `git status` with a compact view of the branch and the changed files, grouped
# by state, when executed without args.
@complete external
export def --wrapped "git status" [...args] {
    if ($args | is-not-empty) {
        ^git status ...$args
        return
    }

    let status = parse-status
    let reset = ansi reset
    let changed = $status.entries | where kind == changed
    let groups = [
        {
            name: unmerged
            color: $RED
            entries: ($status.entries | where kind == unmerged | insert code { $in.xy })
        }
        {
            name: staged
            color: $GREEN
            entries: ($changed | insert code { $in.xy | str substring 0..0 } | where code != ".")
        }
        {
            name: unstaged
            color: $RED
            entries: ($changed | insert code { $in.xy | str substring 1..1 } | where code != ".")
        }
        {
            name: untracked
            color: $RED
            entries: ($status.entries | where kind == untracked | insert code "?")
        }
    ] | where { $in.entries | is-not-empty }

    let sections = $groups | each {|group|
        [
            $"(ansi attr_bold)($group.name)($reset)"
            ...($group.entries | each {|entry|
                let path = if ($entry.orig | is-empty) { $entry.path } else { $"($entry.orig) → ($entry.path)" }
                $"  ($group.color)($entry.code | fill --width 2) ($path)($reset)"
            })
        ] | str join (char newline)
    }

    [(status-summary $status) ...$sections] | str join $"(char newline)(char newline)"
}

# `git add` with a nice fzf view for staging and unstaging changed files when
# executed without args.
@complete external
export def --wrapped "git add" [...args] {
    if ($args | is-not-empty) {
        ^git add ...$args
        return
    }

    let operation = operation-in-progress
    let header_args = if ($operation | is-empty) { [] } else { [--header $operation] }

    # The lines are of the form `<XY> <path> <original path> <display>`; see
    # `fzf-internal-git-add-list`.
    ""
    | (
        ^fzf ...$GIT_FZF_OPTS ...$header_args
        --ansi
        --delimiter (char tab)
        --with-nth 4
        --bind "start:change-prompt(add ❯ )+reload(fzf-internal-git-add-list)"
        --bind "tab:transform(fzf-internal-git-add-toggle-stage {1} {2} {3})"
        --preview "fzf-internal-git-add-preview {1} {2} {3}"
    )
    | ignore
}

# `git diff` with a nice fzf view of changed files when executed without args.
@complete external
export def --wrapped "git diff" [...args] {
    if ($args | is-not-empty) {
        ^git diff ...$args
        return
    }
    let result = ^git diff --name-only
        | (
            ^fzf ...$GIT_FZF_OPTS
            --bind "start:change-prompt(diff ❯ )"
            --preview "git diff --color=always -- {}"
        )
        | str trim
    if ($result | is-not-empty) {
        commandline edit --append $result
    }
}


# `git branch` with a nice fzf view of available branches when executed
# without args.
@complete external
export def --wrapped "git branch" [...args] {
    if ($args | is-not-empty) {
        ^git branch ...$args
        return
    }
    let result = ^git branch --format '%(refname:short)'
        | (
            ^fzf ...$GIT_FZF_OPTS
            --bind "start:change-prompt(branch ❯ )"
            --preview "git log --oneline --color=always -20 {}"
        )
        | str trim
    if ($result | is-not-empty) {
        commandline edit --append $result
    }
}
