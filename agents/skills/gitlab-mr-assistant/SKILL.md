---
name: gitlab-mr-assistant
description: Asiste en la creación de merge requests en Gitlab generando título, descripción y resumen de cambios a partir de git diff y log, y opcionalmente enlazando con issues de Jira. Úsalo cuando el usuario quiera abrir un MR o mejorar la descripción de uno existente.
---

# Asistente de Merge Requests (Gitlab + Jira)

## Cuándo usar este skill

Usar este skill cuando:
- El usuario va a abrir un MR y quiere ayuda con título y descripción.
- El usuario pida "armar el MR", "describir los cambios" o similar.
- Se quiera enlazar un MR con un issue de Jira ya existente.

## Instrucciones

1. **Revisar el estado de la rama**
   - Usar `Shell` para ejecutar:
     - `git status` para ver archivos cambiados.
     - `git diff` (o `git diff HEAD~N` si el usuario lo indica) para ver contenido de cambios.
     - `git log -n 5 --oneline` para contexto reciente.
   - No modificar la configuración de git ni hacer commits sin que el usuario lo pida.

2. **Analizar los cambios**
   - Leer el `diff` con atención:
     - Distinguir entre nuevas features, fixes, refactors, tareas de limpieza.
     - Detectar cambios en:
       - API pública (endpoints, contratos).
       - Modelos de datos.
       - Comportamiento visible en UI.
   - Identificar los puntos relevantes para el MR:
     - Qué problema resuelve.
     - Qué partes del sistema toca.

3. **Construir el título del MR**
   - Generar un título conciso en formato:
     - `[tipo] breve descripción`
   - Ejemplos de tipo: `feat`, `fix`, `refactor`, `chore`.
   - Asegurarse de que refleje el objetivo principal, no los detalles de implementación.

4. **Redactar la descripción estructurada**
   - Seguir una estructura similar a:

     ```markdown
     ## Resumen
     - [1–3 bullets explicando qué se hizo y por qué]

     ## Detalles
     - [cambios importantes a nivel de código, modelos, endpoints, componentes]

     ## Impacto
     - [impacto esperado en usuarios, performance, integraciones]

     ## Plan de pruebas
     - [lista de escenarios probados o a probar]

     ## Plan de rollback
     - [cómo deshacer cambios en caso de problemas]
     ```

   - Mantener el lenguaje claro y directo.

5. **Integración con issues de Jira (opcional)**
   - Si el usuario provee un ID de issue (por ejemplo `EMS-123`):
     - Usar `user-Atlassian-MCP-Server` para leer el issue:
       - Resumir brevemente el objetivo del issue.
       - Verificar que los cambios del MR estén alineados.
     - Incluir en la descripción del MR:
       - Una sección o referencia al issue de Jira (ID y breve resumen).
   - No crear ni cerrar issues sin petición explícita.

6. **Creación del MR en Gitlab (opcional)**
   - Si el usuario pide explícitamente crear el MR:
     - Asegurarse de que la rama tenga los cambios pusheados (`git push`).
     - Usar `user-Gitlab_MCP-Server` para:
       - Crear el MR con título y cuerpo generados.
       - Configurar base/target branch según el flujo del repo (por defecto, `main` o `master`).
   - Devolver al usuario:
     - URL del MR creado.
     - Resumen corto de lo que se configuró (rama origen, destino, título).

7. **Mostrar resultado al usuario**
   - Presentar:
     - Título sugerido.
     - Cuerpo completo de la descripción.
   - Permitir que el usuario ajuste texto si lo desea antes de crear el MR.

## Ejemplos

- El usuario dice: "Necesito MR para la nueva config de whitelabel, está en esta rama."
  - Revisar diff.
  - Generar título tipo `feat(whitelabel): nueva configuración de marca`.
  - Redactar descripción con resumen, detalles, impacto, pruebas.

- El usuario dice: "Creame un MR y linkealo al EMS-123."
  - Leer issue EMS-123 en Jira.
  - Verificar alineación.
  - Crear MR en Gitlab con la referencia al issue.

