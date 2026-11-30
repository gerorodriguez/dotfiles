---
name: frontend-performance-inspector
description: Analiza problemas de rendimiento en el frontend usando el navegador integrado para capturar perfiles de CPU y correlacionarlos con logs y métricas de Datadog. Úsalo cuando el usuario reporte pantallas lentas, renders costosos o cuellos de botella en la UI.
---

# Inspector de performance frontend

## Cuándo usar este skill

Usar este skill cuando:
- El usuario reporte que una vista o flujo en la UI es lento.
- Se quieran identificar componentes o funciones que consumen mucha CPU.
- Haya métricas o alertas en Datadog relacionadas con rendimiento en frontend.

## Instrucciones

1. **Aclarar el escenario de rendimiento**
   - Preguntar o inferir:
     - Ruta/pantalla problemática (ej. `/ems/whitelabel`).
     - Acción que dispara la lentitud (ej. abrir modal, cambiar filtro, scroll).
   - Anotar esta información para reproducirla en el navegador.

2. **Preparar el navegador integrado**
   - Usar `cursor-ide-browser`:
     - `browser_tabs` con acción `"list"` para ver si ya hay una pestaña abierta de la app.
     - Si no hay, usar `browser_navigate` a la URL correspondiente.
   - Luego:
     - Usar `browser_lock` para asegurar control de la pestaña mientras se hacen acciones.
     - Obtener un `browser_snapshot` inicial para ver estructura y posibles elementos relevantes.

3. **Capturar un perfil de CPU**
   - Usar `browser_profile_start` para comenzar a perfilar.
   - Reproducir el flujo lento:
     - Navegar a la ruta indicada.
     - Interactuar con los elementos necesarios (clicks, scroll, inputs).
   - Esperar lo suficiente para que se reproduzca la lentitud (usando esperas cortas con snapshots entre medio si hace falta).
   - Usar `browser_profile_stop` para detener el perfilado.
   - Identificar el archivo `cpu-profile-*.json` y su resumen `cpu-profile-*-summary.md`.

4. **Analizar el perfil de CPU**
   - Leer el resumen `cpu-profile-*-summary.md` para:
     - Funciones más calientes (mayor `hitCount` o porcentaje de tiempo).
     - Componentes o hooks de React/Angular que aparezcan repetidamente.
   - Opcionalmente:
     - Leer el JSON completo `cpu-profile-*.json` para confirmar datos importantes:
       - `profile.samples.length`.
       - `profile.nodes[].hitCount` y `profile.nodes[].callFrame.functionName`.

5. **Correlacionar con código**
   - Usar `Grep` y/o `SemanticSearch` para localizar:
     - Los componentes/funciones identificados en el perfil dentro del repo.
   - Leer con `Read` las partes relevantes del código:
     - Revisar render loops, cálculos pesados, efectos sin dependencias, etc.

6. **Correlacionar con Datadog (opcional)**
   - Usar `user-datadog.datadog-vscode-extension-datadog`:
     - Buscar logs, spans o métricas relacionados con la ruta/acción en cuestión.
   - Observar:
     - Errores frecuentes.
     - Llamadas a APIs lentas que puedan contribuir a la percepción de lentitud.

7. **Generar recomendaciones**
   - Agrupar hallazgos en:
     - **Causas probables**: componentes o funciones con alto uso de CPU.
     - **Sospechas secundarias**: llamadas de red lentas, re-renders innecesarios.
   - Proponer mejoras concretas, por ejemplo:
     - Uso de memoización (`memo`, `useMemo`, `useCallback` o equivalentes en el framework).
     - Dividir componentes muy grandes en otros más pequeños.
     - Lazy loading de partes pesadas.
     - Optimizar cálculos costosos (cache, debouncing, throttling).

   - Presentar en formato:

     ```markdown
     ## Análisis de performance

     **Escenario**
     - Pantalla / flujo: [...]
     - Acción lenta: [...]

     **Hallazgos principales**
     - [componente/función] consume X% del tiempo según perfil.
     - [detalle adicional].

     **Recomendaciones**
     1. [recomendación 1]
     2. [recomendación 2]
     3. [recomendación 3]
     ```

8. **Liberar el navegador**
   - Usar `browser_unlock` cuando se hayan terminado todas las acciones en la pestaña actual.

## Ejemplos

- El usuario dice: "Abrir el modal de whitelabel tarda mucho."
  - Reproducir la apertura del modal en el navegador.
  - Capturar perfil.
  - Encontrar el componente y las funciones responsables.
  - Sugerir optimizaciones específicas.

- El usuario dice: "El scroll en la tabla de IAM es pesado."
  - Capturar perfil durante el scroll.
  - Identificar re-renders o cálculos pesados por item.
  - Proponer virtualización, memoización o simplificación de celdas.

