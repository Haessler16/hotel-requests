import type {
  CreateServiceRequestInput,
  RequestStatus,
  ServiceRequest,
} from "./types";

/**
 * Contrato de acceso a solicitudes.
 *
 * - Lectura: `subscribe` + `getSnapshot` (snapshot referencialmente estable).
 *   El mock lo respalda con un store observable; Supabase podrá respaldarlo
 *   con una caché invalidada por consultas y Realtime.
 * - Escritura: métodos async, igual que las llamadas futuras a Supabase.
 */
export interface ServiceRequestRepository {
  subscribe(listener: () => void): () => void;
  getSnapshot(): readonly ServiceRequest[];
  /** Snapshot usado por React durante la hidratación (debe ser estable). */
  getServerSnapshot(): readonly ServiceRequest[];
  create(input: CreateServiceRequestInput): Promise<ServiceRequest>;
  updateStatus(
    requestId: string,
    nextStatus: RequestStatus,
  ): Promise<ServiceRequest>;
}
