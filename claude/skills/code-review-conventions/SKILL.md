---
name: code-review-conventions
description: Revisa diffs de código para detectar violaciones de convenciones del usuario (no any, no console.log, no código comentado innecesario, uso correcto de OnInit y constructores, reutilización de código) y sugiere comentarios de review. Úsalo cuando el usuario pida una revisión rápida antes de abrir o actualizar un MR.
---

# Revisor automático según convenciones

## Cuándo usar este skill

Usar este skill cuando:
- El usuario pida "revisar mis cambios" o "hacer una pre-review".
- Se quiera un checklist rápido de problemas de estilo y convenciones antes de subir el MR.
- Haya sospecha de `any`, `console.log` o código comentado en los cambios nuevos.

## Instrucciones

1. **Obtener el diff a revisar**
   - Usar `Shell` para:
     - `git diff` (por defecto contra `HEAD` o la base indicada).
   - También se puede usar `git diff origin/main...HEAD` si el usuario lo pide.

2. **Leer y segmentar el diff**
   - Identificar:
     - Archivos nuevos.
     - Archivos modificados.
   - Distinguir partes relevantes: cambios en lógica vs. cambios puramente de formato.

3. **Aplicar checklist de convenciones**

   Revisar al menos lo siguiente:

   - **Tipos `any` (TypeScript)**
     - Buscar introducciones de `any` en el diff.
     - Señalar dónde podría existir un tipo más preciso o inferible.

   - **`console.log` / prints**
     - Buscar logs agregados en los cambios nuevos.
     - Marcar como candidatos a eliminar o transformar en logging estructurado si aplica.

   - **Código comentado innecesario**
     - Detectar bloques de código comentado que sean implementaciones alternativas o versiones viejas.
     - Señalar que deberían eliminarse salvo que tengan una razón muy fuerte.

   - **OnInit, constructores e imports**
     - En cambios Angular:
       - Ver si se agregan `OnInit` o constructores sin uso real.
       - Ver si se inyectan dependencias no utilizadas.
     - Señalar posibles simplificaciones.

   - **Reutilización de código**
     - Detectar bloques muy similares copiados en múltiples lugares en el mismo diff.
     - Sugerir extraer helpers, servicios o componentes reutilizables cuando sea claro.

4. **Revisión general de calidad**
   - Valorar brevemente:
     - Nombres de funciones, variables y archivos respecto a guías Google/Angular.
     - Tamaño de funciones/métodos; si algo parece excesivamente grande.

5. **Generar comentarios estructurados**
   - Presentar feedback en formato tipo review:

     ```markdown
     ## Revisión de cambios

     **Observaciones críticas**
     - [archivo:línea] Descripción del problema y por qué importa.

     **Mejoras sugeridas**
     - [archivo:línea] Sugerencia opcional de refactor o limpieza.

     **Notas positivas**
     - [archivo] Aspectos bien resueltos (claridad, separación de responsabilidades, etc.).
     ```

   - Mantener los comentarios:
     - Concretos (mencionar archivo y contexto).
     - Accionables (sugerir qué hacer, no solo qué está mal).

6. **No aplicar cambios automáticamente salvo pedido**
   - Este skill se centra en comentar, no en modificar.
   - Solo usar `ApplyPatch` si el usuario pide explícitamente que se apliquen arreglos concretos.

## Ejemplos

- El usuario dice: "Antes de subir el MR, ¿me revisás la rama?"
  - Leer diff.
  - Detectar `any`, `console.log`, código comentado extraño.
  - Devolver lista de observaciones críticas y sugerencias.

- El usuario dice: "Quiero un listado de cosas a arreglar según nuestras convenciones."
  - Aplicar el checklist completo y devolver los hallazgos agrupados.

