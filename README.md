# seira-termux

Fix for running [`@seira-bot/seira`](https://github.com/seira-bot/seira) on **Android / Termux**.

## Problem

On Termux, running `npx @seira-bot/seira setup` or `npx @seira-bot/seira serve` fails with:

```text
Seira cannot acquire its data-directory lease.
Seira cannot start because it lacks permission to write to its data directory (EACCES).
```

The directory permissions are not actually broken. Android SELinux blocks the hard-link syscall (`link(2)`) for `untrusted_app` with `EACCES`, and Seira uses `fs.linkSync()` to atomically publish its lease file (`seira-server.lease`), `environment-id`, and file locks.

## Fix

This repo installs a small, scoped Node.js preload shim (`lib/link-shim.mjs`) and wrapper (`bin/seira`):

- Falls back `fs.linkSync`, `fs.link`, and `fs.promises.link` to `copyFileSync`/`copyFile` with `COPYFILE_EXCL` **only** when the OS returns `EACCES`, `EPERM`, `ENOTSUP`, or `EOPNOTSUPP`.
- Preserves standard error semantics (`EEXIST`, `ENOENT`, etc.).
- Calls `syncBuiltinESMExports()` so static ESM named imports are patched too.
- Propagates `--import=file://...link-shim.mjs` via `NODE_OPTIONS` (without duplication) so spawned Seira server child processes inherit it.
- Does **not** touch your global `.bashrc`/`.zshrc` `NODE_OPTIONS`.
- Optionally patches any already-cached `~/.npm/_npx/*/node_modules/@seira-bot/seira/cli.js` (import shim + Termux shebang fix).

## Install

```bash
git clone https://github.com/ngewa/seira-termux.git
cd seira-termux
bash install.sh
```

On Termux, `install.sh` installs the `seira` wrapper directly into `$PREFIX/bin/seira` (already on `PATH` by default), so you do not need to edit `.bashrc`/`.zshrc`. On non-Termux Linux it falls back to `~/.local/bin/seira`.

If you already cloned this repo before, update it with:

```bash
cd ~/seira-termux && git pull && bash install.sh
```

## Usage

```bash
seira setup
seira serve
seira serve --lan
```

If `install.sh` patched your cached `_npx` package, `npx @seira-bot/seira ...` also works directly until `npx` clears its cache or downloads a new version. Using the `seira` wrapper survives updates.

## Test

```bash
node --import=file://"$PWD/lib/link-shim.mjs" test/link-shim.test.mjs
```

## Uninstall

```bash
bash uninstall.sh
```

## Notes

- Tested with Node.js `v24.24.0` and `@seira-bot/seira@0.1.238` on Termux (`android-arm64`).
- `@resvg/resvg-js` includes a native `android-arm64` binary and works.
- `@duckdb/node-api` does not currently ship an `android-arm64` binary, so DuckDB SQL features remain unavailable on Termux while the main Seira server runs normally.
