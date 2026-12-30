export type RepositoryErrorCode =
  | "INVALID_INPUT"
  | "ROOM_NOT_FOUND"
  | "USER_NOT_FOUND"
  | "DEPARTMENT_NOT_AVAILABLE"
  | "ARTICLE_NOT_FOUND"
  | "REQUEST_NOT_FOUND"
  | "INVALID_STATUS_TRANSITION"
  | "NOTIFICATION_NOT_FOUND";

/**
 * Error de dominio lanzado por los repositorios. Las pantallas no dependen de
 * su mensaje (siempre en clave técnica): traducen a partir del contexto.
 */
export class RepositoryError extends Error {
  readonly code: RepositoryErrorCode;

  constructor(code: RepositoryErrorCode, message?: string) {
    super(message ?? code);
    this.name = "RepositoryError";
    this.code = code;
  }
}
