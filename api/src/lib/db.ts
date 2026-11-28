import mongoose from "mongoose";
import { env } from "../config/env.js";

export async function connectDb(): Promise<void> {
  mongoose.connection.on("connected", () => {
    console.log("MongoDB connecté");
  });
  mongoose.connection.on("disconnected", () => {
    console.warn("MongoDB déconnecté");
  });
  mongoose.connection.on("error", (err) => {
    console.error("MongoDB error:", err.message);
  });

  try {
    await mongoose.connect(env.MONGO_URI, {
      serverSelectionTimeoutMS: env.NODE_ENV === "production" ? 30_000 : 5_000,
    });
  } catch (err) {
    // En dev on veut pouvoir servir /health même sans DB ; en prod on échoue.
    if (env.NODE_ENV === "production") throw err;
    console.warn("MongoDB injoignable — l'API tourne sans DB (mode dégradé).");
  }
}

export function isDbConnected(): boolean {
  return mongoose.connection.readyState === 1;
}
