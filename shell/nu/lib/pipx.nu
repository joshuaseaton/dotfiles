# `pipx list` as a table of the installed packages when its output is shown in
# the terminal or used by Nushell. Use `^pipx list` for pipx's own output.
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
