# Notificaciones

La Ficha 01 incluye un **centro de notificaciones local**: vive en el navegador, se alimenta de las mutaciones de la demo y no envía nada fuera del dispositivo. No hay Web Push, service worker, VAPID, correo ni Realtime.

## Modelo local

Tipos en `src/modules/notifications/types.ts`:

```ts
type NotificationType = "new_request" | "status_change" | "general";
type NotificationAudience = "reception" | DepartmentKey;

interface AppNotification {
  id: string;
  propertyId: string;
  type: NotificationType;
  audience: NotificationAudience[];
  payload: NotificationPayload;   // carga semántica, sin texto traducido
  createdAt: string;
  readAt: string | null;          // lectura global de la demo
  requestId: string | null;
}
```

### Carga semántica

| `payload.kind` | Campos | Origen |
| --- | --- | --- |
| `new_request` | `requestCode`, `roomNumber`, `departmentKey`, `itemCount` (suma de cantidades) | `buildNewRequestNotification()` al crear una solicitud |
| `status_change` | `requestCode`, `roomNumber`, `departmentKey`, `status` | `buildStatusChangeNotification()` al avanzar un estado |
| `general` | `messageKey` (`pool_maintenance`, `breakfast_hours`, `demo_welcome`) | `buildGeneralNotification()` en el seed |

El texto visible **no se guarda**: `buildNotificationCopy()` (`src/modules/notifications/presentation.ts`) compone título, cuerpo y etiqueta de tipo en el idioma activo usando los diccionarios y los nombres localizados de departamentos. Cambiar de idioma reescribe las notificaciones existentes sin migrar datos.

### Audiencias y ámbitos

| Evento | `audience` |
| --- | --- |
| Nueva solicitud de un departamento | `["reception", "<departmentKey>"]` |
| Cambio de estado | `["reception", "<departmentKey>"]` |
| Aviso general | `["reception", "housekeeping", "maintenance", "room_service"]` |

La UI muestra la campana solo en los paneles de staff (departamento y recepción), no en la experiencia de huésped. El ámbito visible depende de la pantalla:

- **Recepción** (`/demo/reception`): notificaciones con audiencia `reception`.
- **Departamento** (`/demo/department`): notificaciones del departamento activo (pestaña seleccionada). El contador de no leídas y la campana siguen a la pestaña activa.

`NotificationCenter` (`src/components/notifications/notification-center.tsx`) abre un `Sheet` lateral con:

- resumen de no leídas y subtítulo con el ámbito;
- filtro **Todas / No leídas** (con contador);
- lista ordenada de más reciente a más antigua;
- clic en una notificación no leída → `markAsRead(id)`;
- **Marcar todas como leídas** → `markManyAsRead(ids)` solo sobre las no leídas del ámbito visible;
- estado vacío diferenciado para “sin notificaciones” y “sin no leídas”;
- pie con aviso de modo demo.

Los estados de lectura se reflejan de inmediato en la campana (`notifications-badge`, máximo “9+”) y en la lista.

### Seed

El seed genera **12 notificaciones** con fechas relativas a `now`:

- 9 eventos de solicitud (`new_request` y `status_change`) asociados a las solicitudes `SR-1044`–`SR-1052`, algunas ya leídas y otras no;
- 3 avisos generales (`demo_welcome`, `breakfast_hours`, `pool_maintenance`).

El seed no genera notificaciones para `SR-1041`–`SR-1043` (solicitudes ya completadas antes de la ventana de actividad reciente). Al restablecer la demo se regeneran las 12 notificaciones.

Tras crear una solicitud y avanzar sus 3 estados, cada evento añade una notificación no leída para recepción y para el departamento. En la ejecución E2E de referencia (Governança), el ámbito `housekeeping` muestra 10 notificaciones (5 no leídas) frente a las 6 iniciales del seed (1 no leída).

> Las dos notificaciones “Nova solicitação · Quarto 304” visibles tras crear una solicitud corresponden a `SR-1052` (seed, 3 ítems) y `SR-1053` (nueva, 4 ítems); no son un duplicado.

## Límites de la implementación local

- **Solo navegador actual**: otra pestaña o dispositivo no recibe las notificaciones; no hay sincronización (el `DemoStore` no escucha `storage`).
- **Sin entrega fuera de la app**: si la app está cerrada o en segundo plano no hay aviso; no hay sonido, vibración ni badge del sistema.
- **Lectura global de demo**: `readAt` es único por notificación. En producción la lectura debe ser por usuario y ámbito (la lectura de recepción no debe marcar la del departamento).
- **Sin preferencias**: no se puede silenciar un tipo, elegir idioma de notificación ni configurar horarios.
- **Sin historial paginado**: todas las notificaciones del seed y de la sesión se mantienen en memoria/`localStorage`; no hay archivado ni retención.
- **Reset**: restablecer la demo elimina las notificaciones generadas y vuelve a las 12 del seed.

## Plan futuro de Web Push (fuera de alcance de la Ficha 01)

Cuando exista backend, el centro local se conserva como historial in-app y se añade Web Push como canal de entrega. Arquitectura prevista:

```text
Mutación (crear solicitud / cambiar estado / aviso)
   └─ RPC o trigger en Supabase crea la notificación y sus audiencias
        └─ Edge Function `send-push` (service_role)
             ├─ resuelve destinatarios por propiedad/rol/audiencia + RLS
             ├─ consulta push_subscriptions activas del usuario
             ├─ envía Web Push firmado con VAPID (claves privadas en secrets)
             └─ registra entregas/fallos; elimina suscripciones 404/410
```

Componentes necesarios:

1. **Service worker** (`public/sw.js` o generado): escucha `push`, muestra notificación con icono/badge y abre la URL correcta (`/demo/department` o `/demo/reception` según ámbito) en `notificationclick`.
2. **Suscripción del usuario**: tras login, pedir permiso explícito (`Notification.requestPermission()`) en un gesto del usuario; `pushManager.subscribe({ applicationServerKey })`; guardar la suscripción en `push_subscriptions` (endpoint, `p256dh`, `auth`, `user_id`, `property_id`, `user_agent`, `created_at`) con RLS de solo lectura/borrado propio.
3. **Edge Function de envío**: invocada por el backend tras crear la notificación (o por cron para avisos programados). Usa `web-push` con VAPID; nunca se llama desde el cliente con `service_role`.
4. **Preferencias**: opt-in por usuario, por tipo de evento y por ámbito (recepción/departamento), horario silencioso para avisos no urgentes.
5. **Payload mínimo**: título y cuerpo localizados en el idioma preferido del usuario (o genéricos si no se conoce); sin notas del huésped ni datos sensibles en la pantalla de bloqueo. La carga semántica completa se obtiene al abrir la app.
6. **Idempotencia y reintentos**: una notificación = un evento; deduplicar por `notification_id` + `user_id`; reintentar con backoff y limpiar suscripciones caducadas.
7. **iOS/Safari**: Web Push requiere app instalada en la pantalla de inicio (iOS 16.4+); documentar y ofrecer fallback in-app. Sin permiso, la notificación sigue disponible en la campana.
8. **Pruebas**: unidad para la composición de copy, integración para RLS/audiencias, E2E con permiso de notificaciones simulado, y prueba real en Chrome/Android/iOS instalado.

Hasta que todo eso exista y esté aprobado, **no** se registra service worker ni se pide permiso de notificaciones en la app.
