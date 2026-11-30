---
name: api-esco
description: >
  Contexto completo del proyecto api-esco: arquitectura NestJS, módulos financieros, endpoints de rendimientos, benchmark, cartera y cotizaciones. Incluye buenas prácticas, convenciones de código, lógica de días hábiles, metodología TWR con quota-partes, la integración con app-net, y referencia a la documentación ESCO API v16. Usar cuando se trabaje sobre este repositorio en cualquier tarea: bugfixes, nuevos features, análisis o refactors.
---

# api-esco — Contexto del Proyecto

## Stack y Arquitectura

**Framework:** NestJS v11 + TypeScript v5.4
**Base de datos:** PostgreSQL (principal, TypeORM v0.3.10) + MSSQL (legacy, nombre `'mssql'`)
**Infraestructura:** Redis (cache + Bull queues), RabbitMQ (Slack/Email/Notifications)
**Observabilidad:** Datadog DD-Trace (`src/utils/tracer.ts`, importado en `main.ts`)
**Puerto:** 3000. Prefijo global: `api/`. Versioning URI: `api/v1.0/`

### Estructura de módulos (patrón consistente)
```
src/[módulo]/
├── [módulo].module.ts
├── controllers/[nombre].controller.ts
├── services/[nombre].service.ts
├── dto/[nombre]-dto.ts
├── entity/ o entities/[nombre].entity.ts
└── repositories/[nombre].repository.ts  (cuando aplica)
```

### Módulos clave
| Módulo | Responsabilidad |
|--------|----------------|
| `rendimientos-diarios` | Cálculo diario de rendimiento de cartera, rendimiento mensual precalculado |
| `benchmark` | Índices de mercado (inflación, dólar, Merval, S&P500, saldo remunerado) |
| `cartera` | Tenencias y valuaciones de cartera vía ESCO API |
| `cotizaciones` | Precios históricos de monedas e instrumentos |
| `customers` | Datos de clientes + MEP calculator |
| `order-manager-connector` | Feriados, órdenes del mercado |
| `esco-connector` | API legacy core (login con JWT, retry automático) |

---

## Convenciones de Código

- **Prefijo `_` en privados:** `private readonly _logger`, `private readonly _rendimientosDiariosRepository`
- **Logger por clase:** `private readonly _logger = new Logger(ClassName.name);` — niveles: `log`, `warn`, `error`, `debug`
- **Inyección de dependencias:** siempre vía constructor con `private readonly`
- **Headers internos:** se reciben como `headers: any` y se propagan a conectores. Usar `this._mepCalculatorService.getHeaders(originalHeaders)` para limpiarlos
- **Excepciones NestJS tipadas:**
  - `BadRequestException` (400) → validaciones, parámetros inválidos
  - `NotFoundException` (404) → recurso no encontrado
  - `InternalServerErrorException` (500) → error inesperado de servicio externo
  - `PreconditionFailedException` (412) → precondición de negocio no cumplida (ej: días faltantes)
- **DTOs con class-validator:** siempre `@UsePipes(new ValidationPipe({ transform: true, transformOptions: { exposeDefaultValues: true }, whitelist: true }))` en controllers
- **Migraciones:** nunca `synchronize: true`. Usar `npm run migration:generate` y revisar antes de aplicar

---

## Manejo de Fechas y Días Hábiles

**Servicio:** `src/utils/date.service.ts` — **siempre usar este servicio, nunca manipular fechas manualmente.**

### Métodos clave de DateService
```typescript
isBusinessDay(date: Date, holidays?: string[]): boolean         // sáb/dom = false
isNonBusinessDay(date: Date, holidays: string[]): boolean       // incluye feriados
getLastBusinessDay(startDay?: Date, holidays?: string[]): string // ISO string del último día hábil
getNextWorkDay(date: Date, holidays: string[]): Date
subtractDaysAndFormat(date, days): { from: string; to: string } // resta días calendario
parseIsoStringToLocalDate(isoString: string): Date              // sin problemas de TZ
getBusinessDaysInRange(from, to, holidays?): { businessDays, allDays }
formatDate(date): string   // YYYY-MM-DD
```

### Regla de oro para rangos de fechas
**El rango "últimos 30 días" se calcula así:**
1. `fechaHasta` = último día hábil (retroceder desde hoy hasta encontrar un día hábil)
2. `fechaDesde` = `fechaHasta - 30 días calendario`. Si cae en finde/feriado → avanzar al próximo día hábil

Esto replica exactamente lo que hace el datepicker de app-net y garantiza que ambos coincidan.

**Implementación canónica** (`getMonthlyFechaDesde` en `rendimientos-diarios.service.ts`):
```typescript
private getMonthlyFechaDesde(fechaHasta: string, holidays: string[] = []): string {
  const { from: rawFechaDesde } = this._dateService.subtractDaysAndFormat(fechaHasta, 30);
  const fechaDesdeObj = this._dateService.parseIsoStringToLocalDate(rawFechaDesde);
  while (!this._dateService.isBusinessDay(fechaDesdeObj, holidays)) {
    fechaDesdeObj.setDate(fechaDesdeObj.getDate() + 1);
  }
  return fechaDesdeObj.toISOString().split('T')[0];
}
```

### Feriados
- Siempre vienen de `OrderManagerConnectorService.getHolidays(headers)` → `GET public/holidays?fechaDesde=2022-01-01`
- El benchmark **rechaza** fechas en finde/feriado con `BadRequestException`
- Zona horaria del sistema: `America/Argentina/Buenos_Aires`

---

## Módulo Rendimientos-Diarios (FOCO PRINCIPAL)

### Entidad `RendimientosDiarios`
```
src/rendimientos-diarios/rendimientos-diarios.entity.ts
Tabla: rendimientos_diarios
Constraint único: (customerId, fecha)
```

| Campo | Tipo | Descripción |
|-------|------|-------------|
| `customerId` | number | FK del cliente |
| `fecha` | date string | Fecha del registro (YYYY-MM-DD) |
| `carteraPesos` / `carteraDolar` | double | Valuación final de cartera del día |
| `valorDolar` | double | Cotización MEP usada ese día |
| `movimientosPesos` / `movimientosDolar` | double | Inflows + Outflows netos |
| `compensacionPesos/Dolar` | double (default 0) | Compensaciones de ese día |
| `tipoCompensacion` / `descripcionCompensacion` | string | Metadata de compensación |
| `ventaChequesPesos/Dolar` | double (default 0) | Venta de cheques |
| `rendimientoMensualArs` / `rendimientoMensualUsd` | double nullable | **Precalculado** al crear el registro |

### Endpoints del controller
| Ruta | Método | Descripción |
|------|--------|-------------|
| `customers/get-rendimiento-cartera` | GET | V1 legacy — directo a ESCO sin DB |
| `v2.0/customers/rendimiento-cartera` | GET | V2 — quota-partes, sin DB (usa V3 si rol="Rendimientos") |
| `v3.0/customers/rendimiento-cartera` | GET | **V3 canónica** — quota-partes desde DB |
| `customers/rendimiento-cartera/instrumentos` | GET | Filtrado por instrumento |
| `customers/rendimientos` | GET | Lista de registros diarios en rango |
| `customers/:customerId/create-rendimiento` | POST | Crear registro de un día |
| `customers/:customerId/rendimientos-dashboard` | POST | Dashboard completo (performance + composición + movimientos) |
| `customers/create-masive-rendimiento` | POST | Bulk para múltiples clientes |
| `customers/rendimientos-cron` | POST | Cron automático (1er día de cada mes) |
| `customers/rendimientos` | DELETE | Eliminar rango de registros |
| `customers/:customerId/rendimiento-mensual` | GET | Rendimiento mensual precalculado |

### Cuándo usar cada versión de rendimiento-cartera
- **V1** (`get-rendimiento-cartera`): Casos donde no se quiere persistir en DB, consultas puntuales legacy
- **V2** (`v2.0/rendimiento-cartera`): Usa quota-partes pero consulta ESCO directamente. Si el usuario tiene rol "Rendimientos", internamente delega a V3
- **V3** (`v3.0/rendimiento-cartera`): **Versión recomendada para nuevos desarrollos.** Lee datos de la DB (ya guardados), más performante y consistente

### Flujo de creación de un rendimiento diario (`createRendimientoDiario`)
```
1. Verificar si ya existe para (customerId, fecha) → evitar duplicados
2. Obtener precio MEP del día hábil más cercano
3. Llamar ESCO API: POST 'get-rendimiento-cartera' → CarteraPerformanceResponse
4. Extraer resultadoFinal (tpRegistro = 'Valuación Final') de resultados2
5. Calcular movimientos de resultados1 (solo tipos INFLOW_OUTFLOW)
   - Pesos: val directo
   - Dólares: valEmi directo / Pesos → val / dolar.middle
6. Obtener compensaciones y venta de cheques del día
7. Guardar en DB
8. Recalcular y guardar rendimientoMensual (últimos 30 días ajustados)
```

---

## Metodología TWR con Quota-Partes

**IMPORTANTE: No modificar el algoritmo sin entender la metodología financiera.**

El rendimiento se calcula con **Time-Weighted Return (TWR)** implementado con quota-partes (similar a un fondo de inversión):

### Concepto
- Cada cliente tiene una cantidad de quota-partes (`quantQuotaParte`)
- Cada quota-parte tiene un valor (`valQuotaParte`)
- El rendimiento = variación del valor de la quota-parte, independiente de los movimientos

### Fórmula
```
rendimientoCartera = (valQuotaParteFinal / valQuotaParteInicial - 1) * 100
rendimientoAnualizado = (rendimientoDirecto / diasDelPeriodo) * 365
```

### Ajuste por movimientos
```typescript
// INFLOW (movimiento > 0): el cliente deposita
valorQuotaParteAnterior = carteraAnterior / quantQuotaParteAnterior
quantQuotaPartesNuevas = movimiento / valorQuotaParteAnterior
quantQuotaParte += quantQuotaPartesNuevas
valQuotaParte = carteraActual / quantQuotaParte

// OUTFLOW (movimiento < 0): el cliente retira
valQuotaParte = (cartera - movimiento) / quantQuotaParte
quantQuotaParte += movimiento / valQuotaParte
```

### Caso especial: cartera inicial en cero
Si `rendimientos[0].cartera === 0`, se descarta desde el inicio hasta el primer día con movimiento > 0 y se recalcula desde ahí. **Esta lógica existe tanto en `getRendimientoCarteraV3` como en `calculateMonthlyPerformanceFromRendimientos`.**

---

## Compensaciones y Venta de Cheques

**Regla de negocio crítica:** Las compensaciones y venta de cheques son operaciones financieras que **no deben distorsionar el rendimiento de cartera**.

- Se guardan en la entidad como campos separados (no mezclados con movimientos)
- En el dashboard se restan del `result` del performance para mostrar el rendimiento "puro"
- Se valida si el cliente tiene cheques fondeados u operados antes de calcular (`validateIfHaveChequesOrCompensaciones`)
- Si las hay, se lanza error con `PerformanceErrorType.chequesFondeados` / `PerformanceErrorType.compensaciones`
- Los tipos de operación están en `helpers/rendimientos.constants.ts`:
  ```typescript
  FinancialOperations = {
    COMPENSACIONES: 'Compensaciones',
    COMITENTE_PUENTE: 'Comitente Puente',
    VENTA_CHEQUES: 'Venta Cheques'
  }
  ```

---

## Rendimiento Mensual Precalculado

**Endpoint:** `GET customers/:customerId/rendimiento-mensual`
**Campo en entidad:** `rendimientoMensualArs` / `rendimientoMensualUsd`

### Cómo se genera
- Se calcula **automáticamente** cada vez que se crea/actualiza un rendimiento diario
- Método: `calculateAndUpdateMonthlyPerformance(customerId, fecha)`
- Usa la misma lógica de quota-partes aplicada sobre los 30 días previos

### Cómo se lee (`getMonthlyPerformance`)
1. Obtener feriados al inicio (necesarios para calcular el rango correcto)
2. `fechaHasta` = último día hábil (si hoy es finde, retroceder)
3. `fechaDesde` = `getMonthlyFechaDesde(fechaHasta, holidays)` — 30 días ajustados
4. Validar que existan todos los días hábiles del rango en la DB (`validateBusinessDaysRendimientos`)
5. Retornar el registro de DB con `rendimientoMensualArs/Usd`

**Debug log disponible:**
```
[getMonthlyPerformance] customerId=X fechaParam=none → rango: 2026-01-26 / 2026-02-24
```

---

## Benchmark

**Endpoint:** `GET /benchmark`
**Archivo:** `src/benchmark/services/benchmark.service.ts`

### Índices calculados
| Índice | Fuente | Campo en respuesta |
|--------|--------|--------------------|
| Inflación (CER) | BCRA API pública | `porcentajeInflacion` |
| Dólar Oficial | CotizacionesService | `porcentajeDolarOficial` |
| Dólar MEP | MepCalculatorConnectorService | `porcentajeDolarMep` |
| Merval | Yahoo Finance (`^MERV`) | `porcentajeMerval` |
| S&P 500 | Yahoo Finance (`SPY.BA`) | `porcentajeSpy500` |
| Saldo Remunerado | ESCO FCI (`FSTPESA AR`) | `porcentajeSaldoRemunerado` |

### Restricción de fechas
El benchmark **rechaza** fines de semana y feriados con `BadRequestException`:
```typescript
if (this.isWeekend(date) || holidays.includes(date)) {
  throw new BadRequestException('No se puede calcular el rendimiento de cartera en fines de semana y/o feriados');
}
```
Esto es correcto e intencional: los mercados no operan esos días.

---

## Integración con app-net (Frontend Angular)

### Cómo construye las fechas el datepicker
- Archivo: `app-net/src/app/components/datepicker-selector/datepicker-selector.component.ts`
- Al elegir "Últimos 30 días": calcula `to = validateInitialDate(hoy)` → retrocede hasta día hábil
- Luego `from = to - 30 días` → si cae en finde, retrocede hasta día hábil
- Convierte a ISO con `moment(value).toISOString()` → genera `T03:00:00.000Z` (zona ARG)

### Endpoint del datepicker
```
POST /r/1.0/finance/customers/:id/rendimientos-dashboard?fechaDesde=...&fechaHasta=...&moneda=USD
```

### Endpoint de la card de portfolio (rendimiento mensual)
```
GET /r/1.0/finance/customers/:id/rendimiento-mensual
```
No recibe fechas — el backend las calcula internamente.

### Por qué deben coincidir
La card de portfolio muestra `rendimientoMensualUsd` del endpoint mensual.
El datepicker con "30 días" llama al dashboard con las fechas calculadas por el frontend.
**Si los rangos de fechas difieren, los porcentajes serán distintos.** La solución (ya implementada) es que el backend use la misma lógica de ajuste de fechas que el frontend.

---

## Servicios Externos Clave

### MepCalculatorConnectorService
- Cotizaciones MEP (buy/sell/middle) por rango o día específico
- `middle = (buy + sell) / 2`
- Solo devuelve el **último precio del día** (si hay varios intradiarios)
- Lanza `InternalServerErrorException` si los headers son inválidos

### OrderManagerConnectorService
- `getHolidays(headers)` → array de strings de fechas feriadas (desde 2022-01-01)
- `getOrders(params, headers)` → órdenes del mercado en un período

### EscoConnectorService
- API legacy core — maneja login JWT con renovación automática
- Si tarda más de 10 segundos en responder, envía alerta a Slack vía RabbitMQ
- Endpoint de rendimiento: `POST get-rendimiento-cartera` → `CarteraPerformanceResponse { resultados1, resultados2, resultados3 }`

---

## Tipos Importantes

```typescript
// Respuesta de rendimiento de cartera
interface RendimientoResponse {
  valQuotaParte: number;
  quantQuotaParte: number;
  rendimientoCartera: number;       // % total del período
  yieldsDetails: RendimientoCarteraRows[];
}

// Detalle diario
interface RendimientoCarteraRows {
  fecha: string;
  valCartera: number;
  quantQuotaParte: number;
  valQuotaParte: number;
  monto: number;
  rendimientoDirecto: number;       // acumulado, no anualizado
  rendimientoAnualizado: number;    // proyectado a 365 días
}

// Constantes de tipos de registro (ESCO API)
REGISTER_TYPE = {
  INITIAL_VALUE: 'Valuación Inicial',
  FINAL_VALUE: 'Valuación Final',
  CURRENCY_INFLOW: 'Ingreso de Moneda',
  CURRENCY_OUTFLOW: 'Egreso de Moneda',
  TITLES_INFLOW: 'Ingreso de Títulos',
  TITLES_OUTFLOW: 'Egreso de Títulos',
  EXPENSES: 'Gastos',
  RESULT: 'Resultado',
}

// Headers de usuario propagados entre servicios
interface InternalHeader {
  'x-user-id': string;
  'x-user-email': string;
  'x-user-cuil': string;
  'x-user-name': string;
  'x-user-roles': string;
}
```

---

## Archivos de Referencia Rápida

| Archivo | Propósito |
|---------|-----------|
| `src/rendimientos-diarios/services/rendimientos-diarios.service.ts` | Servicio principal (2000+ líneas) |
| `src/rendimientos-diarios/rendimientos-diarios.entity.ts` | Entidad DB |
| `src/rendimientos-diarios/helpers/rendimientos.constants.ts` | Constantes y helpers de negocio |
| `src/benchmark/services/benchmark.service.ts` | Cálculo de índices de mercado |
| `src/utils/date.service.ts` | Utilidades de fechas y días hábiles |
| `src/utils/interface.ts` | InternalHeader, SignedUser, HttpAdapter |
| `src/customers/services/mep-calculator.service.ts` | Cotizaciones MEP |
| `src/order-manager-connector/services/order-manager-connector.service.ts` | Feriados y órdenes |
| `src/config/config.ts` | Variables de entorno y hosts de servicios externos |
| `src/migrations/` | Historial de migraciones TypeORM |

---

## ESCO API v16 — Documentación Upstream

La documentación completa de la API de ESCO (upstream que consume este servicio) está en:
**`docs/esco-api-v16.txt`** (27.800 líneas, 538 KB)

Para consultar un endpoint: `sed -n 'LINEA,+80p' docs/esco-api-v16.txt`

### Autenticación ESCO

- Token JWT obtenido via `POST /seguridad` con usuario/password de VBHome
- Header: `Authorization: Bearer <token>`
- El token vence periódicamente — `esco-connector` maneja la renovación automática
- Línea de referencia en doc: **1067**

### Índice de secciones (número de línea en docs/esco-api-v16.txt)

| Sección | Línea | Endpoints clave |
|---------|-------|-----------------|
| Seguridad / Autenticación | 1067 | POST seguridad (login) |
| **Acreencias** | 1184 | get-dividendos, get-servicios, get-tipos-acreencia, get-acreencias (6077) |
| **Administrar Cuenta Comitente** | 1317 | insert-cuenta-comitente, insert-cuenta-bancaria-comitente, patch/delete/get domicilio, insert-persona, condominios |
| **Cotizaciones** | 9824 | get-cotizaciones, get-cotizaciones-cierre-search, get-cotizaciones-paginada, get-cotizaciones-panel, get-cotizaciones-fondos, get-cotizaciones-históricas, get-cotizaciones-historicas-fci, get-cotizaciones-monedas, get-all-cotizaciones-monedas |
| **Cuenta Corriente** | 10943 | get-ctaCorriente-monetaria, get-ctaCorriente-intrumentos, get-ctaCorriente-consolidada |
| **Cuentas** | 11711 | searchAccount, get-cuentas-bloqueadas, esta-cuenta-bloqueada, get-cuentas-bancarias-comitente, get-cuentas-por-cuit, get-detalle-cuenta |
| **Estado de Cuenta** | 15629 | get-posiciones, get-tenenciaval, get-tenenciaval-vencimientos |
| **Exportación PDF** | 16652 | get-comprobante-PDF-Sync, get-comprobante-PDF-ID, get-comprobante-PDF, export-report-ctacorriente-* |
| **Instrumentos** | 16918 | get-abreviaturas-instrumento, get-instrumentos-backoffice-paginada, get-instrumento, get-fondos |
| **Rendimientos** | ~17800 | get-rendimiento-cartera (endpoint core TWR) |
| **Consulta de Movimientos** | ~6587 | get-boletos, get-movimientos-manuales, get-garantias-ordenes, get-notas-débito-crédito, get-posiciones-abiertas, get-posiciones-fondos-paginada, get-recibos-comprobantes, get-retencionesIIBB, get-transferencia-titulos, get-operaciones-exterior |
| **Tablas del Sistema** | 20529 | get-monedas, get-bancos, get-tipos-documento, get-tipos-cuenta-bancaria, get-mercados, get-canales, get-roles, get-tipos-fondos, get-tipos-manejo-cartera, etc. |
| **Transaccional — FCI** | 23371 | insert-solicitud-suscripcion-fci, insert-solicitud-rescate-fci, insert-solicitud-fci-lista, insert-liquidacion-fci-lista, ejecutar-proceso-masivo |
| **Transaccional — Órdenes** | 24279 | insert-orden-compra, insert-orden-venta, previsualizar-orden-compra/venta, insert-oferta-orden, insert-ejecucion-orden |
| **Transaccional — Cheques** | 25195 | insert-orden-compra/venta-cheque, previsualizar-orden-compra/venta-cheque |
| **Transaccional — Cauciones** | 25549 | insert-caucion-colocadora/tomadora, previsualizar-caucion-* |
| **Transaccional — Futuros** | 25879 | insert-orden-compra/venta-futuro, insert-oferta-orden-futuro, previsualizar-* |
| **Transaccional — Garantías** | 26296 | insert-garantia-orden, insert-devolución-garantía-orden, cancelar-garantias-orden |
| **Transaccional — Mov. Manuales** | 26478 | insert-movimiento-manual, insert-movimiento-manual-lista |
| **Transaccional — Disponibles** | 22646 | get-disponible-fdo, get-disponible-mon, get-disponible-tit |
| **Seguridad (gestión)** | 27712 | cambiar-password, encriptar, insert-solicitud-registro-usuario |

### Estructura típica de un endpoint en el doc

```
HTTP request: POST -> get-[nombre]
Request
  Campo          Descripción
  public tipo campo { get; set; }   Descripción del campo
  ...
Response
  Campo          Descripción
  ...
```

### Notas de integración

- Los campos del request usan nomenclatura C# (`public tipo nombre { get; set; }`)
- Las fechas en ESCO son strings con formato `YYYY-MM-DDTHH:mm:ss` o `MM/DD/YYYY`
- Muchos endpoints de consulta son POST aunque semánticamente sean GETs
- El `esco-connector` abstrae auth + retry; nunca llamar directamente con axios desde otros módulos
