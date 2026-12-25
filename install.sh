#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="${HOME}/.local/lib/seira-termux"
SHIM_DST="${LIB_DIR}/link-shim.mjs"

# Install into Termux $PREFIX/bin when available (always on PATH by default).
if [[ -n "${PREFIX:-}" && -d "${PREFIX}/bin" && -w "${PREFIX}/bin" ]]; then
  BIN_DIR="${PREFIX}/bin"
  STALE_BIN="${HOME}/.local/bin/seira"
else
  BIN_DIR="${HOME}/.local/bin"
  STALE_BIN=""
fi
BIN_DST="${BIN_DIR}/seira"

mkdir -p "${LIB_DIR}" "${BIN_DIR}"
install -m 0600 "${REPO_DIR}/lib/link-shim.mjs" "${SHIM_DST}"
install -m 0755 "${REPO_DIR}/bin/seira" "${BIN_DST}"

# Remove older ~/.local/bin/seira copy if migrating to $PREFIX/bin.
if [[ -n "${STALE_BIN}" && -f "${STALE_BIN}" ]] && grep -q "seira-termux/link-shim.mjs" "${STALE_BIN}" 2>/dev/null; then
  rm -f "${STALE_BIN}"
fi

# Ensure wrapper shebang works on Termux even without termux-exec LD_PRELOAD.
if command -v termux-fix-shebang >/dev/null 2>&1; then
  termux-fix-shebang "${BIN_DST}"
elif [[ -n "${PREFIX:-}" && -x "${PREFIX}/bin/bash" ]]; then
  sed -i "1s|^#!/usr/bin/env bash$|#!${PREFIX}/bin/bash|" "${BIN_DST}"
fi

# Also patch any already-cached npx @seira-bot/seira cli.js so `npx @seira-bot/seira` works directly.
PATCHED=0
for cli in "${HOME}"/.npm/_npx/*/node_modules/@seira-bot/seira/cli.js; do
  [[ -f "${cli}" ]] || continue
  node -e '
const fs = require("node:fs");
const [cliPath, shimPath, prefix] = process.argv.slice(1);
let content = fs.readFileSync(cliPath, "utf8");
const importLine = `import ${JSON.stringify(shimPath)};`;
const lines = content.split("\n");
const envPath = prefix && fs.existsSync(`${prefix}/bin/env`) ? `${prefix}/bin/env` : null;
let changed = false;

if (envPath && lines[0] === "#!/usr/bin/env node") {
  lines[0] = `#!${envPath} node`;
  changed = true;
}
if (!content.includes(shimPath)) {
  const insertAt = lines[0].startsWith("#!") ? 1 : 0;
  lines.splice(insertAt, 0, importLine);
  changed = true;
}
if (changed) {
  fs.writeFileSync(cliPath, lines.join("\n"), { mode: fs.statSync(cliPath).mode & 0o777 });
  console.log("patched:", cliPath);
} else {
  console.log("already patched:", cliPath);
}
' "${cli}" "${SHIM_DST}" "${PREFIX:-}"
  PATCHED=$((PATCHED + 1))
done

echo "Installed:"
echo "  shim:    ${SHIM_DST}"
echo "  wrapper: ${BIN_DST}"
if [[ "${PATCHED}" -eq 0 ]]; then
  echo "  npx cache: none found yet (run 'seira setup' to download and start)"
fi

if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
  echo ""
  echo "Note: add ${BIN_DIR} to your PATH:"
  echo "  export PATH=\"${BIN_DIR}:\$PATH\""
fi
