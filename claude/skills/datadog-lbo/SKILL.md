---
name: datadog-lbo
description: Consulta e investigación en Datadog alineada con LBO (entornos prod y next, servicios por repo, APM y logs correlacionados). Usar cuando el usuario pida logs, trazas, métricas, servicios, dashboards o monitores en Datadog, o depurar incidentes de backends del monorepo/workspace.
---

# Datadog (LBO)

## Antes que nada

1. Si el MCP falla o faltan herramientas: leer la skill **datadog-mcp-setup** (configuración de dominio MCP) y, si hace falta, invocar `check_datadog_mcp_setup` en el servidor MCP de Datadog.
2. **Servidor MCP:** `user-datadog.datadog-vscode-extension-datadog`.
3. **Antes de cada llamada MCP:** leer el descriptor JSON del tool en `mcps/user-datadog.datadog-vscode-extension-datadog/tools/` para parámetros exactos.
4. **Telemetry:** todos los tools relevantes exigen `telemetry.intent`: texto breve en **inglés**, contexto de la tarea, **sin** URLs con datos sensibles, **sin** secretos ni PII.

## Cómo está organizado el observability en esta empresa

### Entornos (`env`)

- **`prod`:** producción. Filtrar con `env:prod`.
- **Next / pre-prod:** en la práctica los logs usan sobre todo **`dev-next`** en la faceta `env` (y a veces valores compuestos o múltiples facetas, p. ej. aparición conjunta de `dev-next` y `next` en el mismo evento). Cuando el usuario diga **“next”**, empezar por `env:dev-next` y, si el volumen es bajo o no hay resultados, ampliar con `env:next` o `env:(dev-next OR next)`.

Siempre **acotar por `env`** además de `service` para no mezclar entornos.

### Servicios (`service`) y repositorios

- El nombre de servicio en Datadog **suele coincidir** con el **nombre del repo** en kebab-case (`order-manager`, `api-esco`, `mdc`, `bind-connector`, `api-gateway`, etc.).
- **Recursos satélite** (colas, BD, cache) suelen aparecer como servicios **aparte** con sufijos: `*-amqp`, `*-redis`, `*-postgres`, `*-mongodb`, `*-mssql`.
- **Dependencias HTTP externas** a menudo aparecen como “servicio” con el **host** destino (`api.bind.com.ar`, dominios de terceros, etc.), útil para ver latencias o errores salientes en APM.

Para listar o descubrir nombres reales: **`search_datadog_services`** (query opcional por `name:` / `team:`).

### Estándar en código y despliegue

- Variables típicas: `DD_ENV`, `DD_SERVICE`, `DD_VERSION`, `DD_LOGS_INJECTION`, `DD_TRACE_SAMPLE_RATE`; en deploy, archivo montado vía **`DATADOG_ENV_FILE`** en `deploy/docker-compose.yml`.
- Convenciones de logging (español, JSON, correlación trace–log, cuidado con PII y alertas): ver en el repo **`docs/instructivo-estandarizacion-logs-datadog.md`**.

## Qué tool MCP usar

| Necesidad | Tool |
|-----------|------|
| Líneas de log en bruto, explorar mensajes, descubrir atributos | `search_datadog_logs` (no para counts agregados) |
| Conteos, `GROUP BY`, ventanas de tiempo, SQL sobre logs | `analyze_datadog_logs` |
| Catálogo de servicios / nombres exactos | `search_datadog_services` |
| Trazas / spans | `search_datadog_spans`, `get_datadog_trace`, `aggregate_spans` |
| Métricas | `search_datadog_metrics`, `get_datadog_metric`, `get_datadog_metric_context` |
| Dashboards, monitores, incidentes, RUM, hosts | tools `search_datadog_*` correspondientes |

Reglas del propio Datadog (resumen):

- Atributos de índice / tags estándar: `service`, `env`, `version`, etc. (sin `@`).
- Atributos “raw” o mensaje: prefijo **`@`** (p. ej. `@http.status_code`, `@dd.trace_id`).
- Si no está claro si algo es `source` o `service`, probar `(source:foo OR service:foo)`.

## Plantillas de consulta (logs)

```text
service:<repo> env:prod
service:<repo> env:dev-next
service:<repo> env:(dev-next OR next) status:error
service:<repo> env:prod @dd.trace_id:<id>
```

Para diagnóstico de error enlazado a APM: buscar el `trace_id` en la UI o en logs con `@dd.trace_id` (cuando exista inyección o logger compatible, según el instructivo).

## Buenas prácticas al investigar con el agente

1. **Siempre** `service` + `env` en filtros salvo que el usuario pida vista global explícita.
2. Ventana de tiempo razonable (`now-1h`, `now-24h`); acortar si hay timeout en análisis SQL.
3. No pegar en queries tokens, JWT, ni datos personales; usar IDs acortados o hashes si el usuario los aportó.
4. Si cambia el formato de logs o mensajes: recordar que **monitores y pipelines** pueden depender del texto (ver apartado 3.8 del instructivo).

## Referencia en el workspace

- Estándar de logs y checklist: [docs/instructivo-estandarizacion-logs-datadog.md](../../../docs/instructivo-estandarizacion-logs-datadog.md) (desde la raíz del workspace: `docs/instructivo-estandarizacion-logs-datadog.md`).
