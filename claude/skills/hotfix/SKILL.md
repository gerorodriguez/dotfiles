---
name: hotfix
description: >-
  Ejecuta un flujo hotfix end-to-end en GitLab y el repo local: issue de
  corrección urgente, rama hotfix/{iid}-{slug} desde main vía MCP, checkout,
  implementación, verificación (lint/tests), commit, push y MR hacia la rama
  objetivo. Usar cuando el usuario invoque /hotfix, pida un hotfix, corrección
  urgente en producción, o ramas hotfix/{issue}-{nombre} desde la rama principal.
---

# Hotfix (/hotfix)

## Cuándo aplicar

- El usuario pide **hotfix**, **/hotfix**, o resolver algo urgente con rama desde `main` (o `master` si así lo indica el proyecto).

## Requisitos previos

- **`project_id` de GitLab** (ID numérico o path URL-encoded, ej. `group/repo`). Si falta, preguntar al usuario.
- **Rama destino del MR (`target_branch`)**: por defecto la **misma** que se usó como `ref` al crear la rama (**`main`**). Si el equipo fusiona hotfixes en `master`, `release`, `production`, etc., el usuario debe indicarlo o confirmarlo antes de crear el MR.

## Herramientas GitLab (MCP)

Antes de llamar cualquier herramienta del MCP de GitLab, **leer el descriptor** del tool en el filesystem del MCP (esquema y parámetros requeridos).

Flujo recomendado (cuatro llamadas, en orden):

1. **`create_issue`**: título claro del problema; descripción con contexto, impacto y criterio de hecho; etiquetas útiles (ej. `hotfix`) si el proyecto las usa.
2. **`create_branch`**: `ref` = rama principal del repo (**`main`** por defecto); `branch_name` = nombre acordado abajo.
3. Tras implementar, commitear y **`git push origin <branch_name>`** (el MR en GitLab exige la rama en el remoto).
4. **`create_merge_request`**: fusionar la rama hotfix en la rama objetivo (ver siguiente sección).

> Usar **`create_merge_request`** con `source_branch` / `target_branch` explícitos. **No** sustituir este flujo por **`create_issue_with_branch_and_mr`** salvo que el usuario lo pida: ese tool puede apuntar a ramas por defecto del proyecto (ej. `develop`) distintas al hotfix desde `main`.

### MR (`create_merge_request`)

- **`project_id`**: el mismo que en los pasos anteriores.
- **`source_branch`**: `hotfix/{iid}-{slug}` (la rama recién pusheada).
- **`target_branch`**: por defecto **`main`** (o la misma `ref` usada en `create_branch`). Si el usuario pidió otra base de integración, usar esa.
- **`title`**: puede coincidir con el del issue o ser una versión corta (ej. mismo título que el issue).
- **`description`**: resumen del cambio; enlace al issue (`https://.../-/issues/{iid}` o referencia `#{iid}`); opcional **cerrar el issue al mergear** con una línea del estilo `Closes #{iid}` si la convención del proyecto lo permite.
- **`labels`**: opcional; alinear con el issue (ej. `hotfix`).

### Nombre de rama: `hotfix/{issue_iid}-{slug}`

- **`issue_iid`**: el **IID** del issue en el proyecto (número corto que muestra GitLab), **no** el ID global, salvo que el equipo use explícitamente el otro. Extraerlo de la respuesta de `create_issue` (campo típico `iid`).
- **`slug`**: derivado del título (o nombre acordado con el usuario): minúsculas, separar palabras con `-`, quitar caracteres no válidos para nombres de rama (`/`, espacios, tildes problemáticas → ASCII), colapsar guiones repetidos. Acortar si el nombre sería excesivamente largo.

Ejemplo: IID `842`, título "Fix timeout en pago" → `hotfix/842-fix-timeout-en-pago`.

## Pasos en orden

Copiar y seguir:

```
- [ ] 1. Issue: crear con MCP (`create_issue`), capturar `iid`.
- [ ] 2. Rama remota: `create_branch` con `hotfix/{iid}-{slug}` y `ref` = main (o la rama principal acordada).
- [ ] 3. Local: `git fetch origin` y `git checkout <branch_name>` (si falla, `git checkout -b <branch_name> origin/<branch_name>` según estado del repo).
- [ ] 4. Implementar la solución mínima necesaria (sin refactors colaterales).
- [ ] 5. Verificar sin errores: al menos **`npm run lint`** y **`npm test`** si el proyecto es Node; si no, usar los comandos equivalentes del repo (Makefile, **`npm run build`**, `pnpm`, etc.). Corregir fallos antes de commitear.
- [ ] 6. Commit: mensaje claro con `git commit -m "mensaje"`.
- [ ] 7. Push: `git push origin <branch_name>`.
- [ ] 8. MR: `create_merge_request` (`source_branch` = rama hotfix, `target_branch` = main u objetivo acordado, título/descripción/enlace al issue y labels si aplica).
```

### Commits

- **No** añadir trailers tipo `Co-authored-by:` ni atribución al agente/Cursor.
- Mensaje conciso en imperativo o estilo habitual del equipo (ej. `fix: ...`).

## Si algo falla

- **Rama ya existe**: no recrear; hacer fetch/checkout y alinear con remoto o coordinar con el usuario.
- **Permisos MCP / API**: informar el error y qué falta (token, `project_id`).
- **Rama principal distinta**: confirmar con el usuario antes de borrar o recrear ramas.
- **`create_merge_request` falla** (ej. rama no en remoto): verificar que el paso 7 (`git push`) se completó en la rama correcta.

## Nota

Si el usuario **no** desea abrir MR (solo issue + rama), puede pedirlo explícitamente; en ese caso omitir los pasos 7–8 solo si ya confirmó que no hará falta integración por MR.
