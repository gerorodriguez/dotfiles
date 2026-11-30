---
name: code-cleanup-rules
description: Limpia código en archivos o carpetas aplicando reglas del usuario: eliminar console.log, evitar any, quitar código comentado innecesario, remover OnInit y constructores sin uso, y ajustar imports obsoletos. Úsalo cuando el usuario pida pasar una escoba de estilo sobre partes del repositorio.
---

# Limpiador de código según reglas del usuario

## Cuándo usar este skill

Usar este skill cuando:
- El usuario pida "limpiar" una carpeta/archivo según convenciones personales.
- Se detecten muchos `console.log`, tipos `any` u OnInit/constructores vacíos.
- Antes de abrir un MR para dejar el código ordenado.

## Reglas clave a aplicar

Respetar estas reglas:
- No dejar `console.log()` ni `print()` en el código.
- Evitar el tipo `any` en TypeScript siempre que sea razonable inferir o definir un tipo.
- No dejar código comentado salvo que aporte contexto imposible de deducir sólo con código.
- No agregar comentarios en el código (DON'T COMMENT THE CODE).
- Remover variables, imports y eventos de ciclo de vida (`OnInit`, constructores) si no se usan.
- Seguir guías de estilo de Google para TypeScript/Angular.

## Instrucciones

1. **Definir alcance**
   - Identificar si el usuario quiere limpiar:
     - Un archivo específico.
     - Una carpeta.
     - Todo el repo (solo si lo pide explícitamente).

2. **Buscar problemas candidatos**
   - Usar `Grep` para detectar:
     - `console.log`, `console.error`, `console.debug`.
     - `any` en archivos `.ts`/`.tsx`.
     - Comentarios largos o bloques de código comentado (patrones como `//` repetidos, `/* ... */`).
     - Interfaces/clases que implementan `OnInit` pero no usan el hook.
   - Usar `Read` para confirmar el contexto antes de cambiar.

3. **Eliminar console.log / prints**
   - Donde se encuentren `console.log` o similares:
     - Si son puramente de debugging, eliminarlos.
     - Si contienen lógica indirecta (ej. devuelven algo usado), refactorizar para que el valor se use sin el log.
   - Asegurar que no se cambie el comportamiento de la función más allá de quitar trazas.

4. **Manejar tipos any en TypeScript**
   - Para cada `any`:
     - Ver si se puede inferir tipo a partir de:
       - Uso de la variable.
       - Respuesta de funciones/servicios.
       - Modelos/interfaces ya definidas.
     - Reemplazar `any` por un tipo concreto o genérico adecuado.
   - Si no hay contexto suficiente, mantener `any` y no inventar un tipo arbitrario.

5. **Eliminar código comentado innecesario**
   - Identificar:
     - Bloques de código comentado que representan implementaciones antiguas.
     - Comentarios que simplemente describen lo obvio.
   - Borrar esos comentarios.
   - No tocar `TODO` con explicación concreta de trabajo pendiente.

6. **Limpiar OnInit, constructores e imports**
   - Detectar clases Angular que:
     - Implementan `OnInit` pero el método `ngOnInit` está vacío o no se usa.
     - Tienen constructores con dependencias no utilizadas.
   - Acciones:
     - Si `ngOnInit` no hace nada útil, remover la implementación y la interfaz `OnInit` del `implements`.
     - Si un parámetro inyectado no se usa, eliminarlo del constructor y ajustar imports.
   - Revisar imports:
     - Donde sea fácil deducir, eliminar imports que no tienen uso en el archivo.

7. **Validar con linter**
   - Ejecutar `ReadLints` sobre los archivos modificados.
   - Si surgen errores simples atribuibles al cambio (por ejemplo, import faltante por renombrar algo), corregirlos.
   - No intentar resolver lints preexistentes complejos a menos que el usuario lo pida.

8. **Proponer o aplicar cambios**
   - Cuando se modifiquen archivos:
     - Utilizar `ApplyPatch` con cambios mínimos y claros.
   - Informar al usuario:
     - Qué archivos fueron tocados.
     - Qué tipo de limpieza se hizo en cada uno (sin pegar grandes bloques de código).

## Ejemplos

- El usuario dice: "Limpia el módulo de whitelabel, hay mucho console.log y OnInit vacíos."
  - Buscar y eliminar logs.
  - Quitar `OnInit` no usado y constructores con dependencias sin uso.
  - Revisar `any` evidentes.

- El usuario dice: "Pasá la escoba por el backend de IAM."
  - Buscar `console.log` y código comentado.
  - Limpiar imports obvios no usados.

