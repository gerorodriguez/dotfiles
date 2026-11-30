---
name: endpoint-param-inspector
description: Investiga qué parámetros admite un endpoint interno (query/path/body/headers) siguiendo el ruteo real desde api-gateway hasta el servicio. Usar cuando el usuario pregunte “qué parámetros admite este endpoint”, “acepta X como parámetro”, “query params de /r/...”, o comparta una URL de api.*.
---

# Endpoint Param Inspector

## Objetivo

Dado un endpoint (por ejemplo `/r/1.0/apps/configs?includeDisabled=true`), identificar:
- **Path**: parámetros de ruta (ej. `:id`, `:key`).
- **Query**: filtros/flags (ej. `includeDisabled`, `key`, `cuitRepresentante`).
- **Body**: campos esperados (para POST/PUT/PATCH).
- **Headers**: headers requeridos o usados (auth, origin, etc.).
- **Ruteo real**: cómo se enruta/rewritea desde `api-gateway` al servicio destino y si el gateway preserva query string.

## Flujo recomendado

### 1) Resolver el ruteo en `api-gateway`

1. Buscar el `location` que matchea el endpoint (ej. `/r/1.0/...`):
   - Buscar el path sin query string, por ejemplo `apps/configs`.
2. Abrir el `.conf` del módulo y ubicar el `proxy_pass`.
3. Registrar:
   - **Servicio destino** (host/puerto del `proxy_pass`, ej. `http://admin-service:3000/...`).
   - **Path destino** (si cambia el path).
   - **Preservación de query string**:
     - Si se usa `$is_args$args`, la query se pasa explícitamente.
     - Si no aparece, confirmar igual en Nginx si el `proxy_pass` mantiene `args` en ese patrón; si hay dudas, recomendar agregar `$is_args$args` o validar con un curl en ambiente.

**Archivos típicos**:
- `api-gateway/proxy.conf` (incluye `modules/rest/v1/*.conf`, etc.)
- `api-gateway/modules/rest/v*/**/*.conf`

### 2) Encontrar el handler real en el servicio destino

1. En el repo/servicio destino, buscar la ruta **sin prefijo de gateway** (ej. si gateway hace `.../apps/configs`, buscar `'/apps/configs'`).
2. Abrir el router/controller y ubicar el método HTTP correspondiente (GET/POST/PUT/DELETE).
3. Extraer parámetros:
   - **Path params**: `req.params.*`
   - **Query params**: `req.query.*`
   - **Body**: `req.body` (y cualquier validación/schema/DTO asociado)
   - **Headers**: `req.headers[...]` o headers tipados

### 3) Seguir a provider/service si aplica

1. Si el router delega a un provider/service (ej. `getAll(params, includeDisabled)`), abrirlo para ver:
   - validaciones adicionales
   - defaults/coerciones (ej. `=== 'true'`)
   - parámetros aceptados “de facto” (filtros soportados)

### 4) Responder con contrato “operativo”

Entregar una respuesta breve con:
- **Endpoint público (gateway)**: `/r/x.y/...`
- **Destino real (servicio)**: `http://<service>:<port>/<path>`
- **Query params**: nombre exacto + tipo + coerción
- **Path params**
- **Body (si aplica)**
- **Notas**: reescrituras, params ignorados, flags que dependen de string exacto, etc.

## Plantilla de salida

Usar este formato:

```markdown
## Parámetros soportados

**Endpoint (gateway)**: `...`
**Destino (servicio)**: `...`

**Query params**
- `param`: tipo — detalle de parseo (ej. `'true'` → boolean)

**Path params**
- `:id`: tipo — detalle

**Body (si aplica)**
- campos principales / DTO / schema

**Notas**
- rewrite/preservación de query string en api-gateway
```

## Ejemplo (del codebase)

Para `/r/1.0/apps/configs`:
- En `api-gateway/modules/rest/v1/apps.conf` se enruta a `admin-service` (`/apps/configs`).
- En `administrator-service/src/module/routes/applications.router.ts` el GET lee `req.query.key`, `req.query.cuitRepresentante`, `req.query.includeDisabled`.

