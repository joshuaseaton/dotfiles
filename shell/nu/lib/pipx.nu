export def installed [] {
    ^pipx list --json |
        from json |
        get venvs |
        items { |name, venv|
            {
                name: $name
                version: $venv.metadata.main_package.package_version
            }
        }
}
