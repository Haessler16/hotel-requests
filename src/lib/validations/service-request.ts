import { z } from "zod";

import { DEPARTMENT_KEYS } from "@/modules/departments/types";
import { REQUEST_PRIORITIES } from "@/modules/service-requests/types";

export const NOTE_MAX_LENGTH = 280;
export const ITEM_QUANTITY_MAX = 20;

export const createServiceRequestSchema = z.object({
  roomId: z.string().min(1),
  departmentKey: z.enum(DEPARTMENT_KEYS),
  priority: z.enum(REQUEST_PRIORITIES),
  note: z.string().trim().max(NOTE_MAX_LENGTH).optional(),
  createdBy: z.string().min(1),
  items: z
    .array(
      z.object({
        articleKey: z.string().min(1),
        quantity: z.number().int().min(1).max(ITEM_QUANTITY_MAX),
      }),
    )
    .min(1)
    .max(30),
});

export type CreateServiceRequestFormValues = z.infer<
  typeof createServiceRequestSchema
>;
