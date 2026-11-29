import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    env: {
      NODE_ENV: "test",
      MONGO_URI: "mongodb://localhost:27017/kimchi_test",
      JWT_ACCESS_SECRET: "test-access-secret-0123456789abcdef0123456789",
      JWT_REFRESH_SECRET: "test-refresh-secret-0123456789abcdef0123456789",
    },
    // Une instance Mongo en mémoire partagée : les fichiers de tests DB
    // s'exécutent les uns après les autres et nettoient leurs collections.
    globalSetup: ["./test/global-setup.ts"],
    fileParallelism: false,
    testTimeout: 30_000,
    hookTimeout: 30_000,
  },
});
