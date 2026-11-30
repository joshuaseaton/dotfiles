# `pipx list` as a table of the installed packages when its output is used by
# Nushell (e.g., piped into another command), and as-is otherwise.
@structured [--json] {
    from json
    | get venvs
    | items {|name, venv|
        {
            name: $name
            version: $venv.metadata.main_package.package_version
        }
    }
}
export extern list []
