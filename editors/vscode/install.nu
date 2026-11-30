# Applies and updates our VSCode configuration.

use std/log
use vscode.nu

cd $env.FILE_PWD

# Install any extensions listed in extensions.json that are not already
# installed.

let installed = vscode installed-extensions
for ext in (open extensions.json | where $it not-in $installed) {
    log info $"Installing VSCode extension: ($ext)"
    ^code --install-extension $ext
}
