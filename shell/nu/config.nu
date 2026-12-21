const BLUE_PASTEL = "#b3d9ff"
const CREAM = "#fff5e6"
const GREEN_PASTEL = "#b8e6b8"
const PEACH_PASTEL = "#ffd1b3"
const PINK_PASTEL = "#ffd1f0"
const PURPLE_PASTEL = "#d1b3ff"
const RED_PASTEL = "#ffb3b3"
const YELLOW_PASTEL = "#fff2b3"

$env.config.color_config = {
    # Commented-out settings show upstream defaults.

    # Data/output colors

    #binary: default
    #binary_ascii_other: purple_bold
    #binary_non_ascii: yellow_bold
    #binary_null_char: { fg: "#6c6c6c" }
    #binary_printable: cyan_bold
    #binary_whitespace: green_bold
    #block: default
    bool: $GREEN_PASTEL
    #cell-path: default
    closure: white
    datetime: $PINK_PASTEL
    duration: $BLUE_PASTEL
    #empty: blue
    filesize: $BLUE_PASTEL
    float: $BLUE_PASTEL
    glob: white
    header: $PEACH_PASTEL
    #hints: dark_gray
    int: $BLUE_PASTEL
    #leading_trailing_space_bg: { bg: "#808080" }
    list: white
    #nothing: default
    range: $YELLOW_PASTEL
    record: white
    #row_index: green_bold
    search_result: { bg: "white", fg: "black", attr: "i" }
    separator: white
    string: $RED_PASTEL

    # Syntax highlighting shapes

    #shape_binary: purple_bold
    shape_block: white
    shape_bool: $GREEN_PASTEL
    shape_closure: white
    shape_custom: white
    shape_datetime: $RED_PASTEL
    shape_directory: white
    shape_external: white
    shape_externalarg: white
    #shape_external_resolved: light_yellow_bold
    shape_filepath: white
    shape_flag: white
    shape_float: $BLUE_PASTEL
    shape_garbage: { fg: "red", attr: "i" }
    shape_glob_interpolation: white
    shape_globpattern: white
    shape_int: $BLUE_PASTEL
    shape_internalcall: {fg: white, attr: "u"}
    shape_keyword: $YELLOW_PASTEL
    shape_list: white
    #shape_literal: blue
    shape_match_pattern: $PEACH_PASTEL
    #shape_matching_brackets: { attr: u }
    shape_nothing: {fg: white, attr: "i"}
    shape_operator: $CREAM
    shape_pipe: $CREAM
    shape_range: $YELLOW_PASTEL
    #shape_raw_string: light_magenta_bold
    shape_record: white
    shape_redirection: $PURPLE_PASTEL
    #shape_signature: green_bold
    shape_string: $RED_PASTEL
    #shape_string_interpolation: cyan_bold
    #shape_table: blue_bold
    shape_variable: $PURPLE_PASTEL
    shape_vardecl: $PURPLE_PASTEL
}
$env.config.auto_pairs.enable = true
$env.config.footer_mode = "always"
$env.config.history.file_format = "sqlite"
$env.config.history.isolation = true
$env.config.ls.use_ls_colors = false
$env.config.max_last_result_size = 10mb  # retain the last output in `$ans.last`
$env.config.rm.always_trash = true  # `rm --permanent` to actually delete
$env.config.show_banner = false
$env.config.status_line.enable = false
$env.config.table.mode = "thin"
$env.config.table.index_mode = "never"
$env.config.table.missing_value_symbol = " ∅ "

# Request the kitty keyboard protocol so terminals that support it (e.g.
# ghostty) report disambiguated keys.
$env.config.use_kitty_protocol = true

$env.config.keybindings ++= [
    {
        name: fzf_history
        modifier: control
        keycode: char_r
        mode: [emacs, vi_normal, vi_insert]
        event: {
            send: executehostcommand
            cmd: "
                let result = (
                    history
                    | get command
                    | reverse
                    | uniq
                    | str join (char newline)
                    | ^fzf ...$env.FZF_CTRL_R_OPTS --query (commandline)
                    | str trim
                );
                if ($result | is-not-empty) { commandline edit --replace $result }
            "
        }
    }
    {
        name: fzf_cd
        modifier: alt
        keycode: char_c
        mode: [emacs, vi_normal, vi_insert]
        event: {
            send: executehostcommand
            cmd: "
                let result = (
                    fd --type d --follow --exclude .git --exclude .jj
                    | ^fzf ...$env.FZF_ALT_C_OPTS | str trim
                );
                if ($result | is-not-empty) { cd $result }
            "
        }
    }
    {
        # Shift+Enter always inserts a newline instead of deferring to
        # reedline's behaviour of only *sometimes* inserting a newline (e.g.,
        # relating to open brace detection) vs. otherwise executing the current
        # command.
        name: insert_newline
        modifier: shift
        keycode: enter
        mode: [emacs, vi_normal, vi_insert]
        event: { edit: insertnewline }
    }
    {
        # Ctrl+C erases the typed command line in place. Reedline's own CtrlC
        # event exits the read without repainting, which leaves the abandoned
        # text on screen, so it is deliberately not sent here.
        name: clear_commandline
        modifier: control
        keycode: char_c
        mode: [emacs, vi_normal, vi_insert]
        event: { edit: clear }
    }
]

let carapace_completer = {|spans: list<string>|
    load-env {
        CARAPACE_SHELL_BUILTINS: (
            help commands
            | where category != ""
            | get name
            | each { split row " " | first }
            | uniq
            | str join (char newline)
        )
        CARAPACE_SHELL_FUNCTIONS: (
            help commands
            | where category == ""
            | get name
            | each { split row " " | first }
            | uniq
            | str join (char newline)
        )
    }

    carapace $spans.0 nushell ...$spans | from json
}

# Offers branches in the order of git's `branch.sort`. As with carapace, the
# values are given a trailing space, and a description so that the menu lists
# one per line.
let git_branch_completer = {|spans: list<string>|
    ^git branch --format "%(refname:short)%09%(subject)"
    | complete
    | get stdout
    | lines
    | where $it !~ '^\(HEAD detached'  # not a branch
    | where $it starts-with ($spans | last)
    | parse "{value}\t{description}"
    | update value { $in + " " }
}

$env.config.completions.algorithm = "fuzzy"  # fuzzy match instead of prefix-only
$env.config.completions.external.completer = {|place|
    # Module subcommands arrive as a single span (e.g., "git log").
    # Split them so the completers see individual words.
    let spans = $place.command | each { split row " " } | flatten

    let completer = match ($spans | first 2) {
        # Flags are always left to carapace.
        _ if ($spans | last) starts-with "-" => $carapace_completer
        [git checkout] | [git switch] | [git branch] => $git_branch_completer
        _ => $carapace_completer
    }
    do $completer $spans
}
$env.config.completions.persistent_menus = true  # keep the menu open while erasing

def create-left-prompt []: nothing -> string {
    let dir = match (do --ignore-errors { $env.PWD | path relative-to $nu.home-dir }) {
        null => $env.PWD
        '' => '~'
        $relative_pwd => ([~ $relative_pwd] | path join)
    }

    let path_color = ansi white
    let separator_color =  ansi white
    let path_segment = $"($path_color)($dir)"

    $path_segment | str replace --all (char path_sep) $"($separator_color)(char path_sep)($path_color)"
}

# The exit code of the last command (if non-zero), the git branch or rebase or
# bisect state, and the time.
def create-right-prompt []: nothing -> string {
    let time_segment = ([
        (ansi reset)
        (ansi white)
        (date now | format date '%H:%M:%S')
    ] | str join)

    let last_exit_code = if ($env.LAST_EXIT_CODE != 0) {([
        (ansi reset)
        (ansi rb)
        ($env.LAST_EXIT_CODE)
    ] | str join)
    }

    let in_git_repo = ^git rev-parse --is-inside-work-tree
        | complete
        | get stderr
        | is-empty

    let git_context = if $in_git_repo {
        let branch = ^git branch --show-current
        let context = if ($branch | is-empty) {
            let first = ^git branch | lines | first
            let detached = $first | parse "* (HEAD detached {at_or_from} {name})"
            let rebasing = $first | parse "* (no branch, rebasing {branch})"
            let bisecting = $first | parse "* (no branch, bisect started on {branch})"
            if ($detached | is-not-empty) {
                $detached.name.0
            } else if ($rebasing | is-not-empty) {
                $rebasing.branch.0 + " (rebasing)"
            } else if ($bisecting | is-not-empty) {
                $bisecting.branch.0 + " (bisecting)"
            } else {
                # Git does not name a detached HEAD that has no reflog.
                ^git rev-parse --short HEAD
            }
        } else {
            $branch
        }
        [(ansi reset) (ansi $PURPLE_PASTEL) $context] | str join
    }

    [$last_exit_code $git_context $time_segment]
    | compact
    | str join (char space)
}

$env.config.prompt.left = {|| create-left-prompt }
$env.config.prompt.right = {|| create-right-prompt }
$env.config.prompt.indicator = $"(ansi white) ❯ "

const DOTFILES = ([$nu.home-dir .dotfiles] | path join)

# Directories to search for scripts when calling `source` or `use`
const NU_LIB_DIRS = [ ([$DOTFILES shell nu lib] | path join) ]

# But of course.
$env.SHELL = $nu.current-exe

if $env.EDITOR? == null {
    # A saner default than Vim. VSCode and Zed will specify their own integrated
    # terminals.
    $env.EDITOR = "micro"
}
$env.MICRO_CONFIG_HOME = ([$nu.home-dir .config micro] | path join)

# The default value, but it's handy in scripts to be able to refer to it without
# taking the location as a hard-coded dependency.
$env.GOBIN = ([$nu.home-dir go bin] | path join)

$env.PATH = ($env.PATH
    | append [ "/bin", "/sbin", "/usr/bin", "/usr/local/bin", "/usr/sbin" ]
    | prepend [
        ([$nu.home-dir .cargo bin] | path join),
        ([$nu.home-dir .local bin] | path join),   # pipx installation directory
        $env.GOBIN,
    ]
    | prepend (match $nu.os-info.name {
        linux => [ /home/linuxbrew/.linuxbrew/bin ]
        macos => [
            /opt/homebrew/bin,
            /opt/homebrew/opt/binutils/bin,
            /opt/homebrew/opt/dosfstools/sbin,
            /opt/homebrew/opt/lld/bin,
            /opt/homebrew/opt/llvm/bin,
            /opt/homebrew/opt/llvm@18/bin,

            # The mac `make` brew package only puts "gmake" in
            # /opt/homebrew/bin; this directory defines a symlink to it called
            # "make".
            /opt/homebrew/opt/make/libexec/gnubin,
        ]
    })
    | uniq)

$env.CCACHE = "ccache"

$env.HOMEBREW_NO_ANALYTICS = 1

# Do not print any hints about changing Homebrew’s behaviour with
# environment variables.
$env.HOMEBREW_NO_ENV_HINTS = 1

# A saner default than less.
$env.MANPAGER = "bat"
$env.PAGER = "bat" # jj uses this.
$env.BAT_THEME = "kanagawa-forest"

# Pastel color scheme for fzf, matching the nushell theme.
let fzf_colors = ({
    fg: "-1"                # terminal default
    bg: "-1"                # terminal default
    hl: $RED_PASTEL         # matched substrings
    "fg+": $RED_PASTEL    # current line text
    "bg+": "-1"             # terminal default
    "hl+": $RED_PASTEL      # current line matched substrings
    prompt: $BLUE_PASTEL
    pointer: $RED_PASTEL
    info: $PEACH_PASTEL
    preview-scrollbar: "white:-1"
    border: white
} | items {|k, v| $"($k):($v)" } | str join ",")

# This command includes an alternate config with internal utilities for defining
# fzf bindings. We keep it separate to not pollute the global command/module
# namespace with these internals.
let fzf_shell_command = ([
    nu
    --config ([$DOTFILES shell nu config.fzf-internal.nu] | path join)
    --commands
] | str join " ")
$env.FZF_DEFAULT_OPTS = ([
    --with-shell $"'($fzf_shell_command)'"

    # Styling.
    --border none
    --color $fzf_colors

    # Navigation.
    --layout reverse
    --multi
    --scroll-off 3

    # Core search bindings.
    --bind "'start:transform<fzf-internal-start>'"
    --bind "'enter:transform<fzf-internal-dispatch-enter>'"
    --bind "'alt-.:transform<fzf-internal-toggle-hidden>'"
    --bind "'alt-o:transform<fzf-internal-toggle-open>'"
    --bind "'ctrl-c:transform<fzf-internal-clear-or-abort>'"
    --bind "'tab:toggle'"
    --bind "'esc:print-query'"

    # Previews.
    --preview "'bat --color=always --style=numbers --line-range=:500 {}'"
    --preview-window border-none
    --preview-window noinfo
    --bind "'ctrl-/:toggle-preview'"
    --bind "'shift-up:preview-up'"
    --bind "'shift-down:preview-down'"
] | str join " ")

$env.FZF_CTRL_R_OPTS = [
    --scheme history
    --no-sort
    --no-preview
    --bind "start:change-prompt(history ❯ )"
    --bind "enter:accept"
    --bind "alt-.:ignore"
    --bind "alt-o:ignore"
    --bind "tab:toggle"
    --bind "esc:print-query"
]

$env.FZF_ALT_C_OPTS = [
    --scheme path
    --no-preview
    --bind "start:change-prompt(cd ❯ )"
    --bind "enter:accept"
    --bind "alt-.:ignore"
    --bind "alt-o:ignore"
]
