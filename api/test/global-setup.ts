import { MongoMemoryServer } from "mongodb-memory-server";
import { configureMongoRuntime } from "./mongo-runtime.js";

declare module "vitest" {
  interface ProvidedContext {
    mongoUri: string;
  }
}

// Une seule instance MongoDB en mémoire, sur un port aléatoire et un dbPath
// temporaire : aucun test ne touche à une base locale ou partagée.
export async function setup(ctx: { provide: (key: "mongoUri", value: string) => void }) {
  configureMongoRuntime();
  const mongod = await MongoMemoryServer.create({
    instance: { dbName: "kimchi_test", storageEngine: "wiredTiger" },
  });
  const uri = mongod.getUri("kimchi_test");
  ctx.provide("mongoUri", uri);
  process.env.MONGO_URI = uri;
  return async () => {
    await mongod.stop();
  };
}
