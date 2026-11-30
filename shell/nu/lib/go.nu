# Returns the build info of a given Go binary (à la runtime/debug.BuildInfo).
@example "Show the module and build settings of a binary" "go build-info ~/go/bin/gopls"
export def build-info [binary: path]: nothing -> record {
    let info = ^go version -m $binary
        | lines
        | each { str trim --left }
    let go_version = $info
        | first
        | parse $"($binary): go{version}"
        | get version.0
    let path = $info
        | get 1
        | parse --regex '^path\s+(?<path>.*)'
        | get path.0
    let main = $info
        | where $it starts-with "mod"
        | parse --regex '^mod\s+(?<module>.*)\s+(?<version>.*)\s+(?<sum>.*)'
        | get 0?
    let deps = $info
        | where $it starts-with "dep"
        | parse --regex '^dep\s+(?<module>.*)\s+(?<version>.*)\s+(?<sum>.*)'
    let settings = $info
        | where $it starts-with "build"
        | parse --regex '^build\s+(?<key>(-|_|[a-z]|[A-Z])+)=(?<value>.*)'
        | select key value
        | sort-by key
    {
        go_version: $go_version,
        path: $path,
        main: $main,
        deps: $deps,
        settings: $settings,
    }
}

# Outputs a table of the installed Go binaries in $env.GOBIN.
export def installed []: nothing -> table {
    ls $env.GOBIN
    | get name
    | sort
    | each {|bin|
        let info = build-info $bin
        {
            name: ($bin | path basename),
            module: $info.main.module,
            path: $info.path,
            version: $info.main.version,
        }
    }
}

# Returns the latest, known stable version of the module.
@example "Get the latest stable gopls" "go latest-stable-version golang.org/x/tools/gopls"
export def latest-stable-version [module: string]: nothing -> string {
    versions $module
    | each { into semver --loose }
    | where {|v| ($v | into record).pre | is-empty }
    | math max
    | into string
}

# Outputs the installed go version as a table.
export def version []: nothing -> record {
    ^go version
    | parse --regex 'go version go(?<version>.*)\s(?<os>\w+)/(?<arch>\w+)'
    | into record
}

# Returns the list of available versions in reverse order.
export def versions [module: string]: nothing -> list<string> {
    ^go list -versions -m $module
    | split row ' '
    | skip 1
    | reverse
}
