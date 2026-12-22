# `clip copy` and `clip paste`: the builtins, except on Linux, where they hold
# the clipboard in a thread of the nu process, so that copies are lost when it
# exits (e.g., in fzf callbacks). There, xclip-backed overrides are used
# instead.

module builtin {
    export alias copy = clip copy
    export alias paste = clip paste
}

module linux {
    # Copy the input into the clipboard, with structured values as plain table
    # text.
    @example "Copy a string to the clipboard" "'hello' | clip copy"
    @example "Copy a structured value and pass it through" "$env | clip copy --show"
    export def copy [
        --show (-s),  # Display copied value in the output
    ]: any -> any {
        let value = $in
        let text = if ($value | describe) == string { $value } else { $value | table | ansi strip }
        $text | ^xclip -selection clipboard
        if $show { $value }
    }

    # Output the current clipboard content, parsing it as JSON if it looks like
    # JSON. `$env.config.clip.default_raw = true` inverts the --raw flag.
    @example "Paste from the clipboard and try to parse JSON" "clip paste"
    @example "Paste the raw clipboard text" "clip paste --raw"
    export def paste [
        --raw (-r),  # Disable JSON parsing
    ]: nothing -> any {
        let text = ^xclip -o -selection clipboard
        if $raw != $env.config.clip.default_raw or ($text | str trim --left) !~ '^[{\["]' {
            return $text
        }
        try { $text | from json } catch { $text }
    }
}

# The choice is made at parse time, since that is when `use` is resolved.
const impl = if $nu.os-info.name == "linux" { "linux" } else { "builtin" }
export use $impl *
