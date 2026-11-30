---
name: codebase-explorer
description: Explora y mapea módulos y features en el codebase usando búsquedas semánticas y textuales. Úsalo cuando el usuario quiera entender dónde vive una feature, localizar puntos de entrada, servicios, componentes o rutas relacionadas con un tema específico.
---

# Exploración de codebase y features

## Cuándo usar este skill

Usar este skill cuando:
- El usuario pregunte "¿dónde se maneja X?", "¿dónde vive la feature Y?" o similar.
- El usuario entre a un repo nuevo o una parte del repo que no conoce.
- Se necesite un mapa rápido de archivos clave para una feature.

## Instrucciones

1. **Aclarar el objetivo de exploración**
   - Identificar el término o feature central: puede ser un concepto de negocio (ej. "whitelabel"), un módulo (ej. "iams roles") o una parte de la app (ej. "panel de permisos").
   - Si el usuario no lo dio explícito, inferirlo de la conversación reciente.

2. **Buscar archivos candidatos**
   - Usar `Glob` para encontrar rutas relevantes por nombre:
     - Buscar patrones razonables como `*auth*`, `*iam*`, `*whitelabel*`, `*role*`, `*permission*` según el término dado.
   - Usar `Grep` con el término principal sobre el repo completo o carpeta relevante.
   - Usar `SemanticSearch` con la misma keyword cuando:
     - La palabra no aparece literal en muchos sitios.
     - El concepto es más abstracto (ej. "lógica de expiración de sesión").

3. **Leer archivos clave**
   - Con `Read`, revisar primero:
     - Puntos de entrada (por convención: `main`, `app.module`, rutas, controladores).
     - Servicios, providers, repositorios, componentes, guards.
   - No leer archivos enormes completos si no es necesario; centrarse en los trozos donde aparece el término.

4. **Construir un mapa de la feature**
   - Identificar y listar:
     - **Punto(s) de entrada**: rutas, componentes raíz, controladores que inician el flujo.
     - **Servicios centrales**: clases o funciones que contengan la lógica de negocio principal.
     - **Modelos/DTOs**: interfaces o clases que representen la entidad principal (ej. `WhitelabelConfig`, `Role`, `Permission`).
     - **Helpers/utilidades**: funciones de soporte reutilizadas.
   - Para cada categoría, anotar:
     - Nombre del archivo.
     - Rol/resumen en 1 frase.
     - Cómo se relaciona con el resto.

5. **Detectar dependencias importantes**
   - Observar importaciones entre archivos clave:
     - Señalar dependencias fuertes (por ejemplo, servicio que depende de otro servicio).
     - Notar si la feature está acoplada a otras áreas (ej. auth, billing).

6. **Presentar un resumen estructurado**
   - Devolver una sección con formato:

     ```markdown
     ## Mapa de la feature: [NOMBRE]

     **Puntos de entrada**
     - [archivo]: resumen breve

     **Servicios principales**
     - [archivo]: resumen breve

     **Modelos/DTOs**
     - [archivo]: resumen breve

     **Helpers / utilidades**
     - [archivo]: resumen breve

     **Notas**
     - [detalle clave o acoplamientos importantes]
     ```

   - Mantener el resumen conciso, pero suficiente para que el usuario sepa por dónde empezar a modificar.

## Ejemplos

- El usuario dice: "¿Dónde se maneja el whitelabel del EMS?"
  - Término: `whitelabel`
  - Acciones:
    - `Grep` de "whitelabel" en el repo.
    - Revisar componentes/modals/servicios donde aparezca.
    - Armar el mapa de archivos y relaciones.

- El usuario dice: "Quiero entender cómo se resuelven los permisos de IAM."
  - Término: `role`, `permission`, `iam`.
  - Acciones:
    - `Grep` de "role", "permission", "iam".
    - `SemanticSearch` de "resolución de permisos" o "authorization".
    - Mapa de rutas → servicio de autorización → repositorio/modelos.

