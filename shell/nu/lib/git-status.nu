# The working tree status, parsed from `git status --porcelain=v2`.
#
# Each entry has
# - kind: one of "changed", "unmerged", or "untracked";
# - xy: the two-character status, X for the index and Y for the working tree,
#   with "." for unmodified and "??" for untracked;
# - path: the path relative to the repository root;
# - orig: the original path of a rename or copy, and empty otherwise.
export def main [
    --all-untracked,  # List the files within untracked directories individually
]: nothing -> record {
    let untracked_files = if $all_untracked { "all" } else { "normal" }
    let result = ^git status --porcelain=v2 --branch --show-stash -z $"--untracked-files=($untracked_files)"
        | complete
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
