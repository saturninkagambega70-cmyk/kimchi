import { existsSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

// Le binaire mongod distribué par mongodb-memory-server est lié à OpenSSL 3.
// Quand le système n'a que libcrypto.so.4, on ajoute au LD_LIBRARY_PATH le
// dossier préparé par scripts/ensure-mongo-libs.mjs (ou KIMCHI_MONGO_LIB_DIR).
const required = ["libcrypto.so.3", "libssl.so.3"];
const systemDirs = ["/lib64", "/usr/lib64", "/lib/x86_64-linux-gnu", "/usr/lib/x86_64-linux-gnu"];
const cacheDir = fileURLToPath(new URL("../node_modules/.cache/kimchi-openssl3/usr/lib64", import.meta.url));

const hasAll = (dir: string) => required.every((lib) => existsSync(join(dir, lib)));

export function configureMongoRuntime(): void {
  if (systemDirs.some(hasAll)) return;
  const candidates = [process.env.KIMCHI_MONGO_LIB_DIR, cacheDir].filter(
    (dir): dir is string => typeof dir === "string" && dir.length > 0,
  );
  const dir = candidates.find(hasAll);
  if (!dir) {
    throw new Error(
      "libcrypto.so.3/libssl.so.3 introuvables. Lancez `npm run setup:mongo-libs` " +
        "ou définissez KIMCHI_MONGO_LIB_DIR (voir README, section Tests d'intégration).",
    );
  }
  const current = (process.env.LD_LIBRARY_PATH ?? "").split(":").filter(Boolean);
  if (!current.includes(dir)) process.env.LD_LIBRARY_PATH = [dir, ...current].join(":");
}
