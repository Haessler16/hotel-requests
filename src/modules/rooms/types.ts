import type { LocalizedText } from "@/types/common";

export interface Room {
  id: string;
  propertyId: string;
  number: string;
  floor: number;
  type: LocalizedText;
}
