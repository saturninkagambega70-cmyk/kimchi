import { Router } from "express";
import { z } from "zod";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { bodySchema, validate, validated, type ValidatedBody } from "../../middleware/validate.js";
import { partnerRequestSchema, type PartnerRequestInput } from "./partner.dto.js";
import { myRequest, submitRequest } from "./partner.service.js";

export const partnerRouter = Router();
partnerRouter.use(requireAuth);

/// Le client soumet sa demande ; ownerId vient du JWT, jamais du body.
partnerRouter.post(
  "/requests",
  requireRole("customer"),
  validate(bodySchema(partnerRequestSchema)),
  async (req, res, next) => {
    try {
      const body = validated<ValidatedBody<z.infer<typeof partnerRequestSchema>>>(req).body;
      const request = await submitRequest(req.auth!.sub, body as PartnerRequestInput);
      res.status(201).json({ data: request });
    } catch (err) {
      next(err);
    }
  },
);

partnerRouter.get("/requests/mine", async (req, res, next) => {
  try {
    const request = await myRequest(req.auth!.sub);
    res.json({ data: request });
  } catch (err) {
    next(err);
  }
});
