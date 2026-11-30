# Updates VSCode extensions.

use std/log
use vscode.nu

const BLACKLIST = [
    "ms-python.debugpy"
    "ms-python.vscode-pylance"
    "ms-python.vscode-python-envs"
]

cd $env.FILE_PWD

log info "Updating VSCode extensions..."

# Update all installed extensions and dump the now up-to-date list back out to
# extensions.json.
^code --update-extensions

let installed = vscode installed-extensions
for ext in ($installed | where $it in $BLACKLIST) {
    log warning $"Bleh! VSCode extension ($ext) was auto-reinstalled; uninstalling..."
    ^code --uninstall-extension $ext
}
$installed | where $it not-in $BLACKLIST | save --force extensions.json
