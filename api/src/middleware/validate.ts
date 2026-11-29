import type { NextFunction, Request, RequestHandler } from "express";
import { z } from "zod";
import { unprocessable } from "../lib/errors.js";

// Tout schéma est appliqué à l'enveloppe { body, query, params } : les schémas
// stricts rejettent ainsi les champs inconnus sans jamais les transmettre.
// Les valeurs validées sont stockées sur req.validated (req.query est un
// getter en Express 5 : on ne peut pas le réassigner).
export interface ValidatedParts {
  body?: unknown;
  query?: unknown;
  params?: unknown;
}
export type ValidatedBody<T> = { body: T };
export type ValidatedQuery<T> = { query: T };
export type ValidatedParams<T> = { params: T };

declare module "express-serve-static-core" {
  interface Request {
    validated?: ValidatedParts;
  }
}

// L'enveloppe contient toujours les 3 clés : c'est le schéma interne qui est
// strict, pas l'enveloppe (sinon query/params seraient « clés inconnues »).
export function bodySchema<T extends z.ZodType>(schema: T) {
  return z.object({ body: schema });
}
export function querySchema<T extends z.ZodType>(schema: T) {
  return z.object({ query: schema });
}
export function paramsSchema<T extends z.ZodType>(schema: T) {
  return z.object({ params: schema });
}

export function validated<T>(req: Request): T {
  return req.validated as T;
}

export function validate<T extends z.ZodType>(schema: T): RequestHandler {
  return (req: Request, _res, next: NextFunction) => {
    const result = schema.safeParse({ body: req.body, query: req.query, params: req.params });
    if (!result.success) {
      const details = result.error.issues.map((issue) => ({
        path: issue.path.join("."),
        message: issue.message,
      }));
      return next(unprocessable("Validation échouée", details));
    }
    const data = result.data as ValidatedParts;
    // Une route peut valider successivement params, query et body : on fusionne
    // au lieu d'écraser les parties déjà validées.
    req.validated = { ...(req.validated ?? {}), ...data };
    if (data.body !== undefined) req.body = data.body;
    next();
  };
}
