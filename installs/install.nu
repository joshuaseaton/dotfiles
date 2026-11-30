use brew.nu
use cargo.nu
use go.nu
use std/log

cd $env.FILE_PWD

# Be sure to do system package installations early, as things below might rely
# upon them.

# OS-specific set-up.
if $nu.os-info.name == linux {
    run ([ linux install.nu ] | path join)
}


#
# Homebrew-installed packages
#

if (which brew | is-not-empty) {
    let installed = brew installed | get name
    let missing = open ([$nu.os-info.name brew.json] | path join)
        | where name not-in $installed
    for pkg in $missing {
        log info $"Installing Homebrew ($pkg.type): ($pkg.name)"
        ^brew install $"--($pkg.type)" $pkg.name
    }
}

# Cargo installations.
let cargo_installed = cargo installed | get name
for crate in (open cargo.json | where $it not-in $cargo_installed) {
    log info $"Installing crate: ($crate)"
    ^cargo install --locked $crate
}

# Go binaries.
for bin in (open go.json) {
    let local = [$env.GOBIN $bin.name] | path join
    if not ($local | path exists) {
        let latest = go latest-stable-version $bin.module
        log info $"Installing ($bin.name) \(($bin.path)@($latest)\)..."
        ^go install $"($bin.path)@($latest)"
    }
}

# pipx installations.
for pkg in (open pipx.json) {
    let local = ([$nu.home-dir .local bin $pkg.name] | path join)
    if not ($local | path exists) {
        log info $"pipx: Installing ($pkg.name) \(($pkg.name)@($pkg.version)\)..."
        ^pipx install $"($pkg.name)==($pkg.version)" --index-url https://pypi.org/simple/
    }
}
