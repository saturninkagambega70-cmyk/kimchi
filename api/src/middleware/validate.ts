import type { NextFunction, Request, RequestHandler, Response } from "express";
import { z } from "zod";
import { badRequest } from "../lib/errors.js";

// Valide body/query/params avec un schéma Zod .strict() — les champs
// inconnus sont droppés (strip), jamais transmis aux services.
export function validate<T extends z.ZodType>(schema: T): RequestHandler {
  return (req: Request, res: Response, next: NextFunction) => {
    const result = schema.safeParse({
      body: req.body,
      query: req.query,
      params: req.params,
    });
    if (!result.success) {
      const details = result.error.issues.map((i) => ({
        path: i.path.join("."),
        message: i.message,
      }));
      return next(badRequest("Validation échouée", details));
    }
    const { body, query, params } = result.data as {
      body?: unknown;
      query?: unknown;
      params?: unknown;
    };
    if (body !== undefined) req.body = body;
    if (query !== undefined) req.query = query as Request["query"];
    if (params !== undefined) req.params = params as Request["params"];
    next();
  };
}
