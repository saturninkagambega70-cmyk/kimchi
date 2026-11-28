import { startServer } from "./app.js";

startServer().catch((err) => {
  console.error("Échec du démarrage :", err);
  process.exit(1);
});
