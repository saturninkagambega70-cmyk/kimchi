import type { NextFunction, Request, Response } from "express";

export class ApiError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
    public readonly details?: unknown,
  ) {
    super(message);
    this.name = "ApiError";
  }
}

export const badRequest = (msg: string, details?: unknown) =>
  new ApiError(400, "bad_request", msg, details);
export const unauthorized = (msg = "Non authentifié") =>
  new ApiError(401, "unauthorized", msg);
export const forbidden = (msg = "Accès refusé") => new ApiError(403, "forbidden", msg);
export const notFound = (msg = "Ressource introuvable") => new ApiError(404, "not_found", msg);
export const conflict = (msg: string, details?: unknown) =>
  new ApiError(409, "conflict", msg, details);
export const unprocessable = (msg: string, details?: unknown) =>
  new ApiError(422, "unprocessable", msg, details);

// Format d'erreur unique pour toute l'API : { error: { code, message, details? } }
export function errorHandler(
  err: unknown,
  _req: Request,
  res: Response,
  _next: NextFunction,
): void {
  if (err instanceof ApiError) {
    res.status(err.status).json({
      error: {
        code: err.code,
        message: err.message,
        ...(err.details !== undefined ? { details: err.details } : {}),
      },
    });
    return;
  }
  // Erreurs Mongoose courantes → codes métier
  if (typeof err === "object" && err !== null) {
    const e = err as { name?: string; code?: number; message?: string };
    if (e.name === "ValidationError") {
      res.status(422).json({ error: { code: "validation", message: e.message ?? "Validation échouée" } });
      return;
    }
    if (e.code === 11000) {
      res.status(409).json({ error: { code: "conflict", message: "Doublon détecté" } });
      return;
    }
    if (e.name === "CastError") {
      res.status(400).json({ error: { code: "bad_request", message: "Identifiant invalide" } });
      return;
    }
  }
  console.error("Erreur non gérée :", err);
  res.status(500).json({ error: { code: "internal", message: "Erreur interne" } });
}
