import fs from "node:fs";
import fsp from "node:fs/promises";
import { syncBuiltinESMExports } from "node:module";
import { pathToFileURL } from "node:url";

const FALLBACK_CODES = new Set(["EACCES", "EPERM", "ENOTSUP", "EOPNOTSUPP"]);
const PATCH_MARK = Symbol.for("seira.termux.linkShim");

// Propagate to spawned Node.js children (e.g. dist-server/index.js) without duplicating.
const importFlag = `--import=${pathToFileURL(import.meta.filename).href}`;
const currentOpts = process.env.NODE_OPTIONS ?? "";
if (!currentOpts.split(/\s+/).includes(importFlag)) {
  process.env.NODE_OPTIONS = currentOpts ? `${currentOpts} ${importFlag}` : importFlag;
}

if (!fs[PATCH_MARK]) {
  const origLinkSync = fs.linkSync;
  const origLink = fs.link;
  const origPromisesLink = fsp.link;
  const origFsPromisesLink = fs.promises.link;

  const isFallbackError = (err) => Boolean(err && FALLBACK_CODES.has(err.code));

  // Android/Termux SELinux blocks link(2) for untrusted_app with EACCES.
  // COPYFILE_EXCL preserves atomic "fail with EEXIST if target already exists" semantics.
  fs.linkSync = function linkSync(existingPath, newPath) {
    try {
      return origLinkSync.call(this, existingPath, newPath);
    } catch (err) {
      if (!isFallbackError(err)) throw err;
      return fs.copyFileSync(existingPath, newPath, fs.constants.COPYFILE_EXCL);
    }
  };

  fs.link = function link(existingPath, newPath, callback) {
    return origLink.call(this, existingPath, newPath, (err) => {
      if (!err || !isFallbackError(err)) return callback(err);
      fs.copyFile(existingPath, newPath, fs.constants.COPYFILE_EXCL, callback);
    });
  };

  const patchedPromisesLink = async function link(existingPath, newPath) {
    try {
      return await origPromisesLink.call(this, existingPath, newPath);
    } catch (err) {
      if (!isFallbackError(err)) throw err;
      return fsp.copyFile(existingPath, newPath, fs.constants.COPYFILE_EXCL);
    }
  };

  fsp.link = patchedPromisesLink;
  if (fs.promises && fs.promises.link === origFsPromisesLink) {
    fs.promises.link = patchedPromisesLink;
  }

  Object.defineProperty(fs, PATCH_MARK, { value: true });
  syncBuiltinESMExports();
}
