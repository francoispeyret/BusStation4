#!/bin/sh
# Double-clic sur macOS ou lancement depuis un terminal dans le dépôt.
set -eu
cd "$(dirname "$0")"
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
export PATH WRANGLER_SEND_METRICS=false WRANGLER_HIDE_BANNER=true
if ! command -v npm >/dev/null || ! node -e 'const [major, minor] = process.versions.node.split(".").map(Number); process.exit(major > 22 || major === 22 && minor >= 19 ? 0 : 1)'; then
    echo "Installe Node.js 22.19 ou plus récent avec npm, puis relance ce fichier." >&2
    exit 1
fi

if ! node -e 'process.exit(require("./node_modules/wrangler/package.json").version === require("./package.json").devDependencies.wrangler ? 0 : 1)' 2>/dev/null; then
    npm ci --ignore-scripts --no-audit --no-fund
fi
if ! node_modules/.bin/wrangler whoami --json >/dev/null 2>&1; then
    echo "Connecte-toi au compte Cloudflare qui hébergera le classement."
    node_modules/.bin/wrangler login --use-keyring --scopes account:read user:read workers_scripts:write d1:write
fi
npm run setup
