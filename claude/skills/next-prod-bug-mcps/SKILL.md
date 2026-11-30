---
name: next-prod-bug-mcps
description: Investiga errores en next o prod con el MCP de Datadog (logs) y GitLab (pipelines, jobs deploy-next/deploy-prod). Contrasta código entre main (prod) y la rama de test desplegada, suele ser beta-release o test según el repo. Usar cuando haya fallos solo en next/test, diferencias vs prod, stacks en servicios desplegados, o correlación logs–rama–commit.
---

# Bugs next vs prod con Datadog y GitLab (MCP)

## Cuándo aplicar

- El error aparece en **next** (o **prod**) pero no en el otro entorno.
- Hay **stack trace** o mensaje en logs y hay que saber **qué rama/commit** corre en cada sitio.
- Hace falta **comprobar si el bug está solo en una rama** sin mezclar teoría con git diff real.

## Antes de llamar herramientas MCP

1. **Esquema obligatorio:** listar y leer el descriptor JSON de cada tool bajo la carpeta `mcps/<servidor>/tools/` del workspace antes de invocar (parámetros, campos requeridos).
2. **Nombre del servidor:** no asumir; el id suele ser `user-Gitlab_MCP-Server` y `user-datadog.*` (extensión Datadog). Confirmar con la carpeta `mcps/` del proyecto o de Cursor.

## Flujo recomendado

### 1. Datadog — ubicar el fallo en el servicio y el tiempo

- Tool típica: `search_datadog_logs` (suele exigir objeto `telemetry` con `intent` en inglés, breve, sin PII).
- Query útil (ajustar facetas reales: `env`, `service`, `@http.url_details.path`, etc.):

  ```text
  env:next ("ReferenceError" OR "id is not defined" OR nombreServicio OR fragmentoRuta)
  ```

  Para **prod**, cambiar `env:next` por la faceta de producción (ej. `env:production`).

- Acotar ventana (`from` / `to`: `now-24h`, `now-7d`).
- En la respuesta suelen venir **service**, **host**, enlace al Log Explorer: conservar URL para el usuario.
- Si no hay resultados: relajar query (`OR` menos términos), ampliar rango, o probar `service:mdc*` / `service:*order-manager*` según el path del API.

### 2. GitLab — qué rama (ref) se desplegó en ese entorno

1. `get_all_projects` con `search` acotado (ej. nombre del repo, `mdc`) para obtener `path_with_namespace` o `id`.
2. `get_project_environments` con ese `project_id`: identificar el entorno (ej. **NEXT**, **PROD**). Sirve para nombres y slugs; el **último deploy** suele inferirse del pipeline.
3. `get_project_pipelines` con `status: success` y límite razonable; inspeccionar el pipeline más reciente que corresponda al entorno.
4. `get_pipeline_jobs` con `pipeline_id`: buscar jobs cuyo nombre coincida con el entorno (patrones vistos: **`deploy-next`**, **`deploy-prod`**, **`deploy-dev`**). Un job **success** en `deploy-next` confirma despliegue a next; el objeto job incluye **`ref`** (rama), **`commit`**, runner/host (a menudo alineado con Datadog).
5. **Atención:** si el job tiene `allow_failure: true`, igual puede haber corrido el deploy; validar `status` del job.

Resultado esperado: **rama** (`ref` del job) + **SHA** desplegado. En repos de test suele ser **`beta-release`** o **`test`** (confirmar siempre con el `ref` del job, no asumir).

### 3. Git local — comparar código real entre ramas

No inferir “debería ser igual que develop”: comparar **`origin/main`** (típico prod) con la **rama de test** del `ref` de GitLab — en LBO suele ser **`beta-release`** o **`test`**:

```bash
git fetch origin main beta-release   # o: git fetch origin main test
git diff origin/main..origin/beta-release -- ruta/archivo.js
```

(En el segundo comando usar la misma rama que reportó el job, p. ej. `origin/test`.)

Para ubicar el origen del bug en el historial:

```bash
git log origin/main..origin/beta-release --oneline -- ruta/archivo.js   # o origin/test
git blame -L inicio,fin origin/beta-release -- ruta/archivo.js
git log -p -S "stringCaracteristica" -- ruta/archivo.js
```

Interpretación habitual:

- **Muchos commits** solo en la rama de test → integración paralela a `main`; el bug puede existir **solo** en esa línea.
- **`merge-base`** entre `main` y la rama de deploy muestra el ancestro común; lo que esté **solo del lado test/next** explica diferencias de comportamiento.

### 4. Cruzar con el stack del log

- **Línea del stack en el contenedor** (`/app/...`) puede no coincidir con el repo local si el despliegue es otro commit; priorizar **SHA del pipeline** o del job `deploy-next`.
- Si el stack apunta a un símbolo inexistente en la rama local a la que se mira, **ref equivocada** o imagen vieja: volver al paso GitLab + `git show <SHA>:ruta`.

## Ramas de test (LBO)

Las ramas que integran código hacia entornos tipo **next** / test suelen llamarse **`beta-release`** o **`test`** según el proyecto. **Siempre** tomar el nombre exacto del campo **`ref`** en el job de deploy del pipeline (GitLab), no deducir solo por costumbre.

## Patrón real (LBO / mdc) — referencia

En **ems/mdc**, **next** se desplegó vía job **`deploy-next`** con **`ref: beta-release`** (ejemplo comprobado); otros repos pueden usar **`test`**. **Prod** suele alinearse con **`main`**. Esas ramas pueden **diverger fuerte** de `main`: siempre **diff explícito** del archivo afectado.

## Salida para el usuario

Incluir de forma breve:

- Enlace(s) Datadog (query o log).
- Rama + SHA + pipeline/job GitLab.
- Conclusión **sí/no**: ¿el código con el bug está en `main` o solo en la rama de test (`beta-release`, `test`, u otra según `ref`)?
- Siguiente paso sugerido: parche en rama de deploy, cherry-pick, o alinear rutas de merge a `main`.

## Errores frecuentes

- Asumir que **develop** = lo desplegado en next: verificar siempre **job de deploy** y **`ref`**.
- Buscar en Datadog solo por texto sin **`env:`** y mezclar entornos.
- Invocar MCP Datadog/GitLab sin leer el **schema** y fallar por argumentos faltantes (ej. `telemetry`).

## Rutas en Cursor

- Descriptores MCP: carpeta `mcps/` del proyecto (p. ej. `.cursor/projects/.../mcps/`).
- Skills de proyecto: `.cursor/skills/` en el repo (no usar `~/.cursor/skills-cursor/`).
