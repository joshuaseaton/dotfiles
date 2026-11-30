# Returns the installed extensions as a sorted list of names.
export def installed-extensions []: nothing -> list<string> {
    ^code --list-extensions | lines | sort
}
