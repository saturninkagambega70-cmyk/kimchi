// mongodb-memory-server télécharge un mongod lié à OpenSSL 3 (libcrypto.so.3).
// Sur Fedora 45 (OpenSSL 4), le paquet de compatibilité n'est pas installé par
// défaut : on le récupère sans root et on l'extrait dans node_modules/.cache.
// Sur les systèmes qui ont déjà libcrypto.so.3, ce script ne fait rien.
import { existsSync, mkdirSync, readdirSync } from "node:fs";
import { execFileSync, spawnSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const libs = ["libcrypto.so.3", "libssl.so.3"];
const systemDirs = ["/lib64", "/usr/lib64", "/lib/x86_64-linux-gnu", "/usr/lib/x86_64-linux-gnu"];
const cacheDir = join(root, "node_modules", ".cache", "kimchi-openssl3");
const libDir = join(cacheDir, "usr", "lib64");

const hasAll = (dir) => libs.every((lib) => existsSync(join(dir, lib)));

if (systemDirs.some(hasAll) || hasAll(libDir)) {
  console.log("[mongo-libs] OpenSSL 3 disponible — rien à faire.");
  process.exit(0);
}

if (spawnSync("dnf", ["--version"], { stdio: "ignore" }).status !== 0) {
  console.error(
    "[mongo-libs] libcrypto.so.3 introuvable et dnf absent.\n" +
      "Installez la compatibilité OpenSSL 3 (ex. apt install libssl3) ou définissez\n" +
      "KIMCHI_MONGO_LIB_DIR vers un dossier contenant libcrypto.so.3 et libssl.so.3.",
  );
  process.exit(1);
}

mkdirSync(libDir, { recursive: true });
const downloadDir = join(cacheDir, "download");
mkdirSync(downloadDir, { recursive: true });
execFileSync("dnf", ["download", "openssl3-libs", "--destdir", downloadDir], { stdio: "inherit" });
const arch = process.arch === "x64" ? "x86_64" : process.arch;
const rpm = readdirSync(downloadDir).find((file) => file.endsWith(`.${arch}.rpm`));
if (!rpm) throw new Error(`RPM openssl3-libs pour ${arch} introuvable dans ${downloadDir}`);
execFileSync("sh", ["-c", `rpm2cpio "${join(downloadDir, rpm)}" | cpio -idm`], { cwd: cacheDir, stdio: "inherit" });
if (!hasAll(libDir)) throw new Error(`Extraction OpenSSL 3 incomplète dans ${libDir}`);
console.log(`[mongo-libs] Compatibilité OpenSSL 3 prête : ${libDir}`);
