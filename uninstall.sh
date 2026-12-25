#!/usr/bin/env bash
set -euo pipefail

LIB_DIR="${HOME}/.local/lib/seira-termux"
SHIM_DST="${LIB_DIR}/link-shim.mjs"

for cli in "${HOME}"/.npm/_npx/*/node_modules/@seira-bot/seira/cli.js; do
  [[ -f "${cli}" ]] || continue
  node -e '
const fs = require("node:fs");
const [cliPath, shimPath] = process.argv.slice(1);
const content = fs.readFileSync(cliPath, "utf8");
const targetLine = `import ${JSON.stringify(shimPath)};`;
const lines = content.split("\n").filter((line) => line !== targetLine);
if (lines.length !== content.split("\n").length) {
  fs.writeFileSync(cliPath, lines.join("\n"), { mode: fs.statSync(cliPath).mode & 0o777 });
  console.log("unpatched:", cliPath);
}
' "${cli}" "${SHIM_DST}"
done

for candidate in "${PREFIX:-}/bin/seira" "${HOME}/.local/bin/seira"; do
  [[ -n "${candidate}" && -f "${candidate}" ]] || continue
  if grep -q "seira-termux/link-shim.mjs" "${candidate}" 2>/dev/null; then
    rm -f "${candidate}"
    echo "removed: ${candidate}"
  fi
done

rm -rf "${LIB_DIR}"
echo "Removed seira-termux shim and wrapper."
