---
name: mcp-discovery
description: Descubre qué servidores MCP están disponibles (configurados e instalados), lista sus tools/resources y guía cómo invocarlos correctamente (incluyendo autenticación). Úsalo cuando el usuario mencione MCP/MCPs, Atlassian, GitLab, Jira, “qué herramientas tengo”, o pida “usar un MCP”.
---

# MCP Discovery & Usage

## Objetivo

Encontrar de forma confiable:

- Qué MCPs están **configurados** en Cursor.
- Qué MCPs están **instalados** (descriptores locales de tools/resources).
- Qué herramientas tiene cada MCP y **cómo invocarlas** siguiendo las reglas del entorno (leer schema antes de llamar).

## Flujo rápido (checklist)

- [ ] Revisar configuración de servidores en `~/.cursor/mcp.json`
- [ ] Revisar descriptores instalados en `.../mcps/<server>/tools/*.json` (si existe en el workspace/proyecto)
- [ ] Para usar un tool: **leer su descriptor JSON** y recién después invocar
- [ ] Si el server requiere auth y expone `mcp_auth`: ejecutar auth primero
- [ ] Evitar exponer secretos en texto plano (tokens, api keys)

## 1) Listar MCPs configurados (fuente de verdad de Cursor)

1. Leer `~/.cursor/mcp.json`
2. Listar las keys bajo `mcpServers` (nombres de server).
3. Para cada server, registrar:
   - Si usa `command` (stdio) o `url` (SSE/HTTP)
   - `cwd` / `env` si aplica
   - Si hay `credentials`: **tratarlo como secreto** (no repetir valores)

Salida recomendada:
- Nombre del MCP
- Transporte (stdio o SSE)
- Comando o URL (sin credenciales)

## 2) Listar MCPs instalados (descriptores locales)

Buscar carpetas `mcps/` en estos lugares típicos y listar subcarpetas:

- `~/.cursor/projects/<project>/mcps/`
- `~/.cursor/projects/mcps/`

Para cada server detectado, enumerar:

- Tools: `mcps/<server>/tools/*.json`
- Resources (si existen): `mcps/<server>/resources/*.json`

Nota: puede haber MCPs **configurados** en `mcp.json` pero sin descriptores locales, y viceversa.

## 3) Usar un MCP tool (regla crítica: schema-first)

Antes de invocar cualquier tool MCP:

1. Identificar el server (por nombre en `mcp.json` o por carpeta en `mcps/`).
2. Encontrar el descriptor del tool:
   - `.../mcps/<server>/tools/<tool>.json`
3. Leer el JSON y extraer:
   - Nombre exacto del tool
   - Parámetros requeridos/optativos y su tipo
   - Restricciones (formatos, enums, etc.)
4. Recién entonces invocar el tool con los argumentos correctos.

## 4) Autenticación (cuando aplica)

Si el server expone un tool `mcp_auth`:

- Ejecutar `mcp_auth` antes de cualquier otro tool que requiera credenciales.
- Verificar que la auth quedó lista (por respuesta exitosa o por la forma en que el server lo indique).

Si el server usa credenciales en `mcp.json` (p. ej. `apiToken`):

- Considerarlo una configuración sensible.
- Recomendar rotación/revocación si el token quedó expuesto.
- Preferir variables de entorno / secret managers cuando el server soporte `env`.

## 5) Plantilla de respuesta al usuario

Cuando el usuario pida “qué MCPs tengo” o “usá el MCP de X”, responder:

- **MCPs configurados**: lista desde `mcp.json`
- **MCPs instalados**: lista desde descriptores `mcps/`
- **Cómo usar X**:
  - tool(s) relevantes
  - parámetros requeridos (según schema)
  - si requiere auth

## 6) Triggers típicos para aplicar esta skill

Aplicar este flujo cuando el usuario diga:

- “Qué MCPs tengo / tenés”
- “Atlassian MCP / Jira MCP”
- “GitLab MCP”
- “Listá tools disponibles”
- “No me anda el MCP” (primero verificar config + descriptores + auth)

