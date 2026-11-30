---
name: datadog-install-lbo
description: >-
  Guía completa para instalar, configurar y estandarizar Datadog (APM, logs, correlación trace–log) en servicios backend de LBO (Node/NestJS, Python, Go).
  Usar cuando el usuario quiera integrar Datadog en un servicio nuevo, migrar desde Sentry, configurar variables DD, docker-compose, tracer, logger JSON, correlación de errores con trazas, o revisar el checklist de observabilidad.
---

# Datadog — Instalación y estandarización (LBO)

Documento orientado a **cualquier servicio backend** desplegado en la organización.

---

## 1. Objetivos

- **Trazas y métricas** en Datadog (APM) con correlación con logs.
- **Logs estructurados** (JSON en stdout) con niveles claros: `debug`, `info`, `warn`, `error`.
- **Mensajes en español**, descriptivos y **sin datos sensibles** (PII, tokens, secretos).
- **Un solo criterio** por entorno (cambiando verbosidad si aplica).
- **No romper flujos ajenos**: antes de cambiar formato o mensajes, identificar si alertas, parsers u otros procesos dependen del log actual y **actualizar contratos y monitors**.

---

## 2. Infraestructura y variables (checklist GitLab / deploy)

### 2.1 Quitar Sentry (si aplica)

- Eliminar `SENTRY_DSN` de `./deploy/docker-compose.yml`, `.default.env` y documentación.
- Desinstalar paquetes `@sentry/*` e instalar el cliente Datadog del stack:
  - **Node:** `npm install dd-trace`
  - **Python:** `pip install ddtrace`
  - **Go:** módulo `github.com/DataDog/dd-trace-go/v2`

### 2.2 Archivo de plantilla Datadog

Crear **`./.data_dog.default.env`** (valores vacíos o ejemplo):

```bash
DD_ENV=
DD_SERVICE=
DD_VERSION=
DD_LOGS_INJECTION=
# DD_TRACE_SAMPLE_RATE=
```

### 2.3 Docker Compose

**`./deploy/docker-compose.yml`** (producción/next):

```yaml
env_file:
  - ${DATADOG_ENV_FILE}
```

**`./docker-compose.yml`** (desarrollo local):

```yaml
env_file:
  - ./.env
  - ./.data_dog.env
```

### 2.4 GitLab CI/CD → Variables

Variable **`DATADOG_ENV_FILE`** tipo **File** con el contenido acordado por entorno:
`DD_ENV`, `DD_SERVICE`, `DD_VERSION`, `DD_TRACE_SAMPLE_RATE`, `DD_LOGS_INJECTION`.

### 2.5 Inicialización del tracer (Node de referencia)

- Archivo **`tracer.ts` / `tracer.js`** importado **en la primera línea** del entrypoint (antes de Nest/Express).
- Activar **`logInjection: true`** cuando `DD_LOGS_INJECTION=true` para correlación trace ↔ log.

*(Python/Go: seguir guía oficial de ddtrace / dd-trace-go para el framework concreto.)*

### 2.6 Errores y correlación con el trace (obligatorio)

Un log de nivel `error` sin el identificador de traza **no se puede enlazar** con el span en APM.

#### Node.js (`dd-trace`)

Con **`logInjection: true`**, Datadog inyecta `dd.trace_id` y `dd.span_id` solo en loggers **soportados y parcheados**: **Winston**, **Bunyan**, **Pino**, siempre que:
1. Se ejecute `tracer.init({ logInjection: true, ... })` **antes** de crear el transporte del logger.
2. El código use **ese** logger (no `console.log` / `console.error`).

El **Logger por defecto de NestJS no garantiza inyección**. Opciones:

- **Opción A (recomendada):** **`nest-winston`** (o Pino) como `logger` en `NestFactory.create`, con `import './tracer'` como primera línea de `main.ts` y `USE_JSON_LOGGER=true` en deploy.
- **Opción B:** filtro global de excepciones con contexto de span manual:

```typescript
import tracer from 'dd-trace';

function traceContext(): Record<string, string | undefined> {
  const span = tracer.scope().active();
  if (!span) return {};
  const ctx = span.context();
  return {
    'dd.trace_id': ctx.toTraceId(),
    'dd.span_id': ctx.toSpanId(),
  };
}

// En el catch o ExceptionFilter:
this.logger.error({
  message: 'Descripción en español del fallo',
  ...traceContext(),
});
```

#### Python (`ddtrace`)

- Activar `ddtrace.config.logs_injection = True` (o `DD_LOGS_INJECTION=true`) **antes** de `patch_all()`.
- Usar `logging` estándar o structlog con salida JSON.

#### Go (`dd-trace-go`)

- Middleware que crea span por request; en rutas de error incluir **`dd.trace_id`** desde el contexto del span.
- Para goroutines sin contexto, propagar `context.Context` o loguear con el span padre.

#### Verificación

Tras un error forzado en entorno con agente: abrir la trace → pestaña **Logs** debe mostrar el log de error asociado, o buscar por `@dd.trace_id:<id>`.

---

## 3. Estándar de logging

### 3.1 Niveles de severidad

| Nivel     | Uso |
|-----------|-----|
| **debug** | Detalle para diagnosticar en desarrollo; desactivado o muestreado en prod. |
| **info**  | Flujo normal: inicio/fin de operaciones relevantes, eventos de negocio no sensibles. |
| **warn**  | Situaciones anómalas recuperables: reintentos, timeouts recuperados, deprecaciones. |
| **error** | Fallos que impiden completar la operación o indican bug/configuración rota. |

Nivel mínimo en **producción**: `info` (o `warn` si el volumen es muy alto).

### 3.2 Formato estructurado (recomendado)

JSON en una línea por evento (stdout). Incluir siempre:
- `level`, `message`, `timestamp` (ISO 8601)
- `service`, `env` (alineados con `DD_SERVICE` / `DD_ENV`)
- `trace_id` / `span_id` si hay inyección o hook de correlación

Ejemplo:

```json
{
  "level": "info",
  "message": "Orden registrada correctamente",
  "timestamp": "2025-03-18T14:22:01.123Z",
  "service": "api-esco",
  "env": "prod",
  "orden_id": "ORD-***",
  "duracion_ms": 45
}
```

### 3.3 Mensajes en español

- `message`: en **español**, frase clara ("No se pudo conectar con el proveedor de cotizaciones").
- **Nombres de campos**: snake_case o camelCase, consistente en el servicio.
- Códigos de error internos pueden ser en inglés, pero la **descripción** del log en español.

### 3.4 Descriptivo pero sin exponer datos

**Incluir:** IDs acortados/hasheados, códigos de operación, tipo de entidad, duración, código HTTP, nombre de endpoint sin querystring sensible.

**No incluir nunca:** contraseñas, tokens JWT completos, API keys, cookies, número de documento completo, tarjetas, CBU/CVU, mails completos sin enmascarar, cuerpos de request/response con PII.

**Patrones:** email → `g***@dominio.com`; documento → últimos 3 dígitos.

### 3.5 Errores (`error`)

- Log `error` con **mensaje en español** + tipo/código + stack solo donde esté permitido (en prod a veces se omite).
- **Siempre incluir correlación trace** (§2.6).
- Evitar `console.error` sueltos; usar el logger parcheado o el helper de span.
- Un evento `error` principal; no duplicar en 5 líneas.

### 3.6 Requests HTTP (middleware)

- `info` (o `warn` si es lento): método, ruta plantilla (`/api/ordenes/:id`), status, duración ms, **sin cabeceras de autorización**.
- No loguear body por defecto; solo en debug con scrubbing.

### 3.7 Tareas en background / colas

- `info` al inicio y fin del job con id de correlación.
- `warn` en reintentos; `error` tras agotar reintentos.

### 3.8 Dependencias entre servicios, validaciones y alertas (obligatorio revisar)

Antes de mergear cambios de logging, revisar:

1. **Monitors y alertas** en Datadog que buscan texto fijo, regex, facetas o usan log-based metrics.
2. **Pipelines de logs**: processors, filtros, remappers que esperan estructura o nombre de atributo.
3. **Procesos operativos**: scripts, búsquedas guardadas, runbooks que dependen de un patrón literal.
4. **Contratos implícitos entre equipos**.

**Qué hacer:**
- Inventariar en el MR si algún monitor/pipeline/script depende de estos logs.
- Si hay dependencia: coordinar el cambio y actualizar monitor en el mismo despliegue o antes.
- Preferir **`event_code`** (campo estable) sobre texto libre para alertas; el mensaje en español puede evolucionar sin romper Datadog.
- Sin acceso a otros repos: **notificar explícitamente** al equipo responsable qué asunción encontraron y qué cambiará, y **continuar con la implementación** sin bloquear.

---

## 4. Por stack (resumen)

### 4.1 Node (NestJS / Express)

- Logger: **Pino** o **Winston** con formato JSON (**nest-winston** en Nest).
- Import de `dd-trace` / `tracer` **antes** del resto; `logInjection: true` cuando corresponda.
- Evitar `console.log` / `console.error` en código de producción.

### 4.2 Python

- `ddtrace` + logging JSON (structlog, python-json-logger).
- Niveles estándar del módulo `logging`.
- Correlación: integración ddtrace con el framework (FastAPI/Django/etc.).

### 4.3 Go

- Salida JSON (`log/slog` o `logrus` JSONFormatter).
- Tracer al arranque; middleware con span por request para enlazar logs con `trace_id`.

### 4.4 Front (Angular / React)

- No sustituye logs de servidor; usar **RUM Datadog** con cuidado de no enviar PII en eventos personalizados.

---

## 5. Mejoras adicionales recomendadas

1. **Correlation ID / request ID**: propagar un id único por request y loguearlo en toda la cadena.
2. **Campos fijos por servicio**: documentar en README qué campos extra se usan.
3. **Alertas en Datadog**: basadas en ratio de `error` / picos de `warn`, no en texto libre.
4. **Checklist en MR**: "¿Este log puede filtrar datos? ¿Nivel correcto? ¿Español claro?".
5. **Documentar niveles por entorno** en README (ej. prod = info, next = debug opcional).
6. **Dependencias de logs (§3.8)**: listar monitors/pipelines/scripts en el MR de cambios de logging.

---

## 6. Checklist rápido antes de dar por cerrado un servicio

- [ ] Sin Sentry (o migración completada).
- [ ] `dd-trace` / `ddtrace` / Go tracer + variables DD en deploy.
- [ ] `.data_dog.default.env` y `DATADOG_ENV_FILE` en compose de deploy.
- [ ] Logs en JSON a stdout.
- [ ] Niveles `info` / `warn` / `error` usados con criterio.
- [ ] Mensajes en español, descriptivos.
- [ ] Sin secretos ni PII en claro.
- [ ] Correlación trace–log donde el stack lo permita.
- [ ] Todo log `error` en path HTTP (y crítico en background) enlazable a la trace.
- [ ] Revisadas dependencias cruzadas (§3.8): monitors, log pipelines, scripts; alertas actualizadas o `event_code` acordado.
- [ ] Si hay dependencia hacia logs de otro repo detectada en este servicio: avisado al equipo y seguido adelante con la implementación.
- [ ] README del servicio actualizado con convención de logs.

---

## 7. Auditoría de repos (estado al cierre del instructivo)

| Repo | ¿Errores con trace bien capturado? | Notas / acción recomendada |
|------|------------------------------------|----------------------------|
| **accounting-procedures** | **Sí** | Winston + `logInjection: true`; confirmar `USE_JSON_LOGGER=true` en prod. |
| **api-reporting** | **Sí** | Mismo patrón que accounting. |
| **api-granos** | **Sí** | Idem. |
| **api-licitations** | **Sí** | `logs_injection` + logging JSON; mantener import de tracer antes del app. |
| **api-recomendaciones** | **Sí** | Idem. |
| **balance-engine-v2** | **Sí** (flujo HTTP) | Span por request + logrus JSON; revisar errores en goroutines sin contexto. |
| **api-esco** | **No / insuficiente** | Nest con logger por defecto; ajustar con Winston/Pino global o filtro de excepciones con `traceContext()` (§2.6). |
| **bigquery-connector** | **No / insuficiente** | Igual que api-esco. |
| **api-auth** | **No / insuficiente** | `tracer.init()` sin `logInjection` ni service/env explícitos; ajustar init + Winston o filtro global. |
| **api-gd** | **No / insuficiente** | `tracer.init()` sin opciones; ajustar init completo + logger compatible o correlación manual. |
| **mdc** | **Parcial** | `logInjection` según env, pero muchos `console.log/error` en cron y rutas no llevan trace. Sustituir por logger parcheado o añadir contexto de span. |
| **order-manager** | **Sí** (HTTP y paths con span) | Koa + Winston + `logInjection`; `USE_JSON_LOGGER=true` en deploy. Errores en Rabbit/cron sin trace salvo span manual. |
