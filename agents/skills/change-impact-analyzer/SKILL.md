---
name: change-impact-analyzer
description: Analiza el impacto de cambios en funciones, clases o módulos detectando todos sus usos y patrones de llamada. Úsalo cuando el usuario quiera refactorizar una API interna, cambiar la firma de un método o entender qué puede romperse al modificar un componente o servicio.
---

# Analizador de impacto de cambios

## Cuándo usar este skill

Usar este skill cuando:
- El usuario quiera cambiar la firma de una función o método usado en muchos lugares.
- Se esté modificando un servicio central compartido por varias features.
- El usuario pregunte "¿qué más uso tiene X?" o "¿qué rompo si cambio Y?".

## Instrucciones

1. **Identificar el objetivo de análisis**
   - Obtener el símbolo objetivo:
     - Puede ser nombre de clase, función, método o archivo.
   - Si el usuario no lo dio claramente, inferirlo a partir del fragmento de código que está tocando.

2. **Localizar la definición principal**
   - Usar `Grep` para encontrar la definición:
     - Ejemplos: `class Nombre`, `function nombre`, `export const nombre`.
   - Leer con `Read` el archivo donde se define:
     - Confirmar parámetros actuales, tipo de retorno y responsabilidades.

3. **Encontrar todos los usos**
   - Usar `Grep` para buscar:
     - El nombre del símbolo en el repo o carpeta relevante.
   - Incluir:
     - Importaciones.
     - Llamadas directas.
     - Implementaciones de interfaces y overrides (en OOP).
   - Cuando haya ambigüedad de nombre:
     - Usar contexto (ruta, namespace, import) para filtrar falsos positivos.

4. **Agrupar por patrón de uso**
   - Revisar una muestra representativa de llamadas (y, si no es muy grande, todas).
   - Agrupar por:
     - Número de parámetros usados.
     - Tipos de parámetros (ej. a veces se pasan opciones opcionales, otras no).
     - Contexto de uso: UI, servicio, repositorio, pruebas.
   - Anotar:
     - Casos "normales" (uso estándar).
     - Casos "especiales" (overrides, usos con flags poco comunes).

5. **Evaluar riesgos de refactor**
   - A partir de los grupos:
     - Detectar qué patrones serían afectados por el cambio propuesto.
     - Identificar:
       - Llamadas que quedarán con parámetros de menos/de más.
       - Lógica que depende explícitamente del comportamiento actual (ej. manejo de errores).

6. **Generar un plan de refactor**
   - Entregar un plan con estructura:

     ```markdown
     ## Impacto de cambiar [SIMBOLO]

     **Definición actual (resumen)**
     - Firma: [firma textual]
     - Responsabilidad: [1 frase]

     **Usos detectados**
     - [cantidad] llamadas en [cantidad] archivos
     - Patrones de uso:
       - Patrón A: descripción
       - Patrón B: descripción

     **Riesgos**
     - [riesgo 1]
     - [riesgo 2]

     **Plan de refactor sugerido**
     1. Paso 1...
     2. Paso 2...
     3. Paso 3...
     ```

   - Incluir sugerencias concretas para:
     - Orden de modificación de archivos.
     - Posible introducción de API de transición si hace falta.

7. **Opcional: sugerir automatización**
   - Si el cambio es mecánico (ej. agregar un nuevo parámetro con default):
     - Mencionar que se puede preparar un refactor semiautomático con `ApplyPatch` sobre los llamadores.
   - Solo aplicar cambios directos si el usuario lo pide explícitamente.

## Ejemplos

- El usuario quiere cambiar `request(url, options)` a `request(config)`.
  - Detectar todos los llamadores.
  - Agrupar por cómo pasan `options`.
  - Proponer plan en pasos (primero introducir overload, luego migrar, luego limpiar).

- El usuario pregunta "¿Dónde se usa `IamRoleService`?"
  - Buscar importaciones y usos.
  - Clasificar en UI, API handlers, jobs, etc.

