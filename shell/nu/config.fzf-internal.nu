#
# An alternate config used internally in the definition of fzf bindings.
#

use lib/clipboard.nu

const DEFAULT_STATE = {hidden: false, open: false}

const FIND_WITHOUT_HIDDEN = "fd --type f --follow --exclude .git --exclude .jj"
const FIND_WITH_HIDDEN = "fd --type f --follow --unrestricted --exclude .git --exclude .jj"

def get-prompt-state []: nothing -> record {
    let prompt = $env.FZF_PROMPT
    {
        hidden: ("+." in $prompt)
        open: ("open" in $prompt)
    }
}

def prompt-state-to-string [state: record]: nothing -> string {
    let hidden_suffix = if $state.hidden { "+." } else { "" }
    let on_enter = if $state.open { "open" } else { "copy" }
    $on_enter + $hidden_suffix + " ❯ "
}

# Set the default prompt and find command.
export def fzf-internal-start []: nothing -> string {
    let prompt = prompt-state-to-string $DEFAULT_STATE
    [
        $"change-prompt<($prompt)>"
        $"reload<($FIND_WITHOUT_HIDDEN)>"
    ] | str join "+"
}

# Dispatch the enter action in the context of a transform, keying off the
# prompt state to determine whether to open the file or copy its path.
export def fzf-internal-dispatch-enter []: nothing -> string {
    let state = get-prompt-state
    let command = if $state.open {
        $"^($env.EDITOR | split words | first) {+}"
    } else {
        "[{+}] | str join (char newline) | clipboard"
    }
    $"become<($command)>"
}

# Toggle whether hidden files are included in the fzf results, and update the
# prompt accordingly.
export def fzf-internal-toggle-hidden []: nothing -> string {
    mut state = get-prompt-state
    $state.hidden = not $state.hidden

    let new_prompt = prompt-state-to-string $state
    let new_command = if $state.hidden { $FIND_WITH_HIDDEN } else { $FIND_WITHOUT_HIDDEN }
    [
        $"change-prompt<($new_prompt)>"
        $"reload<($new_command)>"
    ] | str join "+"
}

# Toggle whether the "enter" action opens the file or copies its path, and
# update the prompt accordingly.
export def fzf-internal-toggle-open []: nothing -> string {
    mut state = get-prompt-state
    $state.open = not $state.open

    let new_prompt = prompt-state-to-string $state
    $"change-prompt<($new_prompt)>"
}

# The changed files, parsed from `git status --porcelain -z`, as a table of
# - xy: the two-character status, X for the index and Y for the working tree,
#   with "." for unmodified;
# - path: the path relative to the repository root;
# - orig: the original path of a rename or copy, and empty otherwise.
def git-changed-files []: nothing -> table<xy: string, path: string, orig: string> {
    # Every record is NUL-terminated, and that of a rename or copy is followed
    # by a second one giving the original path.
    let fields = ^git status --porcelain -z -uall | split row (char nul) | where { is-not-empty }
    mut files = []
    mut i = 0
    while $i < ($fields | length) {
        let field = $fields | get $i
        $i += 1
        let xy = $field | str substring 0..1 | str replace --all " " "."
        mut orig = ""
        if ("R" in $xy) or ("C" in $xy) {
            $orig = $fields | get $i
            $i += 1
        }
        $files ++= [{xy: $xy, path: ($field | str substring 3..), orig: $orig}]
    }
    $files
}

# List the changed files for the `git add` picker as tab-separated lines of the
# form `<XY> <path> <original path> <display>`, where the first three fields
# are those of `git-changed-files` and are passed back to the callbacks below,
# and the display is in the short format of `git status` with staged files
# italicized.
export def fzf-internal-git-add-list []: nothing -> string {
    git-changed-files
    | sort-by path
    | each {|file|
        let path = if ($file.orig | is-empty) { $file.path } else { $"($file.orig) -> ($file.path)" }
        let short = $"($file.xy | str replace --all '.' ' ') ($path)"
        let index = $file.xy | str substring 0..0
        let display = if $index not-in ["." "?" "U"] {  # staged
            $"(ansi -e '3m')($short)(ansi reset)"
        } else {
            $short
        }
        [$file.xy $file.path $file.orig $display] | str join (char tab)
    }
    | str join (char newline)
}

# Preview a file of the `git add` picker: its contents if untracked or
# conflicted, and otherwise its staged and unstaged diffs.
export def fzf-internal-git-add-preview [xy: string, path: string, orig: string] {
    let index = $xy | str substring 0..0
    let worktree = $xy | str substring 1..1

    let is_untracked = $index == "?"
    let is_conflicted = (
        $index == "U" or $worktree == "U"  # unmerged
        or ($index == "A" and $worktree == "A")  # added
        or ($index == "D" and $worktree == "D")  # deleted
    )
    if $is_untracked or $is_conflicted {
        ^bat --color=always --style=numbers $path
        return
    }

    let has_staged_changes = $index != "."
    let has_unstaged_changes = $worktree != "."
    if $has_staged_changes {
        if $has_unstaged_changes { print $"(ansi attr_bold)staged(ansi reset)" }
        ^git diff --cached --color=always -- $path ...(if ($orig | is-empty) { [] } else { [$orig] })
    }
    if $has_unstaged_changes {
        if $has_staged_changes { print $"(char newline)(ansi attr_bold)unstaged(ansi reset)" }
        ^git diff --color=always -- $path
    }
}

# Toggle the staging state of a file of the `git add` picker and return a
# reload action for use in a transform binding: a file with nothing left to
# stage is unstaged, and any other is staged.
export def fzf-internal-git-add-toggle-stage [xy: string, path: string, orig: string]: nothing -> string {
    let is_fully_staged = ($xy | str substring 1..1) == "."

    if $is_fully_staged {
        ^git restore --staged -- $path ...(if ($orig | is-empty) { [] } else { [$orig] })
    } else {
        ^git add -- $path
    }
    "reload(fzf-internal-git-add-list)"
}

# Clear the query if non-empty, otherwise abort.
export def fzf-internal-clear-or-abort []: nothing -> string {
    if ($env.FZF_QUERY | is-empty) {
        "abort"
    } else {
        "clear-query"
    }
}
