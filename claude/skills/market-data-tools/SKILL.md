---
name: market-data-tools
description: >
  Contexto completo del proyecto market-data-tools: arquitectura Python/WebSocket para
  Primary/Matba Rofex, módulos de arbitraje CI/24hs, pricing de bonos soberanos y ONs
  (TIR/duración Macaulay/Modificada), futuros DLR (TNA/TEA/TEM), monitor de caución,
  alertas Telegram, cliente BCRA, calendario de pagos, global tracker Yahoo Finance,
  endpoint pricer interactivo, mejores prácticas API.
  Usar cuando se trabaje sobre este repositorio en cualquier tarea: bugfixes, nuevos
  features, análisis, refactors, o cuando se agregue una capa API para frontend.
  También activar cuando el usuario mencione "market-data-tools", "Primary Rofex WebSocket",
  "arbitraje CI 24hs", "bond_pricer", "bond_quote", "equity_quote", "fx_futures_quote",
  "caucion alert", "tickers.csv", "OMS_HOST", "OMSClient", "dashboardMD", "useMarketData",
  "data-mappers", "fetchSnapshot", "renta fija dashboard", "global_tracker", "sinteticos_usd",
  "calendar.py", "pricer endpoint", "config/tickers" o "yfinance".
---

# Market Data Tools — Contexto del Proyecto

## Descripción

Sistema Python async para conectarse al OMS de Primary/Matba Rofex vía WebSocket y
obtener market data en tiempo real. Incluye:

- Pricing de bonos soberanos y ONs (TIR, duración Macaulay/Modificada)
- Curva de futuros DLR con TNA/TEA/TEM
- Top 15 acciones/CEDEARs y top 10 ETFs por volumen efectivo (solo 24hs)
- Scanner de arbitraje CI/24hs con alertas Telegram
- Monitor de tasas de caución 1D/3D
- Cliente BCRA para CER y tipo oficial
- Calendario de pagos de renta fija argentina
- Global market tracker (61 activos vía Yahoo Finance, refresh 5 min)
- Endpoint interactivo `/api/pricer/{ticker}` para calcular TIR↔precio

**Stack:** Python 3.x · websockets · aiohttp · numpy · scipy · yfinance · python-dotenv · python-telegram-bot · FastAPI · uvicorn

**Raíz del proyecto:** `/home/gero/proyects/market-data-tools/`

---

## Arquitectura por capas

```
[Primary/Matba Rofex OMS]
  REST  /auth/getToken
  WS    wss://{OMS_HOST}
         │
  ┌──────▼──────────────────────┐
  │ oms_auth.py                 │  Token cacheado (1 req/día)
  │ token_cache.py              │  Persistencia en .token_cache.json
  │ rate_limiter.py             │  Rate limiting por endpoint
  └──────┬──────────────────────┘
         │
  ┌──────▼──────────────────────┐
  │ oms_websocket_connector.py  │  Heartbeat 30s · pong timeout 10s
  └──────┬──────────────────────┘  Reconexión con backoff exponencial
         │
  ┌──────▼──────────────────────┐
  │ oms_client.py               │  API alto nivel · batching ≤1000 inst.
  └──────┬──────────────────────┘
         │
  ┌──────┴──────────────────────┐
  │                             │
  ▼                             ▼
arbitrage_scanner.py       caucion_alert.py
settlement_arbitrage_      (1D / 3D PESOS)
  processor.py
bond_quote.py
equity_quote.py
fx_futures_quote.py
sinteticos_usd.py
         │
  ┌──────▼──────────────────────┐
  │ telegram_notifier.py        │
  │ market_data_store.py (CSV)  │
  └─────────────────────────────┘

[BCRA API pública]
  bcra_client.py  →  CER (var 30) · Dólar oficial (var 4)

[Yahoo Finance]
  api/tasks/global_tracker.py  →  61 activos globales, refresh 5 min

[bond_pricer.py]
  SovereignBondPricer   → bonos soberanos USD (AL30, GD30, AL35…)
  ONPricer              → ONs Ley NY/AR
  FXFuturesCalc         → futuros DLR ROFX
  irr()                 → función base TIR (scipy.brentq, Act/365)
```

---

## Todos los módulos

### Autenticación y conexión

| Módulo | Responsabilidad |
|---|---|
| `oms_auth.py` | Obtención de token con caché y rate limiter integrados |
| `token_cache.py` | JSON `.token_cache.json` · margen seguridad 23h · `get_token()` / `set_token()` / `is_valid()` |
| `rate_limiter.py` | Singleton `get_rate_limiter()` · `can_call(ep)` · `record_call(ep)` · `wait_if_needed(ep)` |
| `oms_websocket_connector.py` | WS base · heartbeat 30s · reconexión · `_on_message` hook |
| `best_practices_config.py` | Constantes y resumen de límites oficiales Primary |

### Configuración centralizada

| Módulo | Responsabilidad |
|---|---|
| `config/tickers.py` | **Fuente única de verdad** para todos los tickers: `ACCIONES` (29), `CEDEARS` (31), `ETFS` (5), `SOVEREIGN_BASE` (12), `ARBITRAGE_TICKERS` (67). `sync_tickers_csv()` para sincronizar `tickers.csv`. |
| `config.py` | `TASA_CAUCION_TNA` · `COMISION_BROKER` · `MIN_PROFIT_PERCENTAGE` · `ALERT_COOLDOWN_SECONDS` |

### Cliente

| Módulo | Responsabilidad |
|---|---|
| `oms_client.py` | `connect()` · `disconnect()` · `send_smd_request(level, entries, products)` · auto-batching ≤1000 |
| `market_data_websocket.py` | WS dedicado a market data · backoff exponencial (5s→5min) |
| `telegram_notifier.py` | `send_message(text)` · formato HTML/Markdown · manejo errores |
| `market_data_store.py` | Guarda cada `Md` en CSV con timestamp |

### Pricing

| Módulo | Responsabilidad |
|---|---|
| `bond_pricer.py` | Motor de pricing: `SovereignBondPricer` · `ONPricer` · `FXFuturesCalc` · `irr()` |
| `bond_quote.py` | CLI: conecta WS, obtiene precio live, calcula TIR/duración · deriva CCL/MEP desde AL30 |
| `equity_quote.py` | CLI: top 15 acciones/CEDEARs y top 10 ETFs por volumen efectivo (solo 24hs) |
| `fx_futures_quote.py` | CLI: curva DLR/ROFX · TNA/TEA/TEM con DTM desde T+2 |
| `sinteticos_usd.py` | Sintéticos USD-linked = LECAP + Futuro DLR. `(1+LECAP_TEA)/(1+Futures_TEA)-1`. Acepta spot manual. |
| `bcra_client.py` | Async client BCRA: `get_cer()` · `get_dolar_oficial()` · series históricas · caché in-memory · lag 10 días hábiles |
| `get_instruments.py` | Descarga lista completa de instrumentos vía `GET /rest/instruments/all` · guarda en `instruments.json` · `--summary` / `--filter TYPE` |
| `caucion_quote.py` | ARS + USD: todos los plazos · `fetch_cauciones()` → `{(moneda, days): {bi, of, la, ev}}` · price en BI/OF/LA es TNA% · retry automático |

### Modelos de datos

| Módulo | Clases |
|---|---|
| `instrument.py` | `MarketData` · `InstrumentDetail` · `TradedInstrument` · `InstrumentWithData` |
| `caucion.py` | `Caucion` · modo colocadora/tomadora · `calcular_fee()` |
| `settlement_trade.py` | `SettlementTrade` · `spread` · `spread_tna` · `pnl_neto` |

### Lógica de negocio

| Módulo | Responsabilidad |
|---|---|
| `settlement_arbitrage_processor.py` | Carga `tickers.csv` · crea pares CI/24hs · detecta oportunidades · calcula P&L multi-instrumento |
| `arbitrage_scanner.py` | Scanner en tiempo real · `ArbitrageScanner` · cooldown configurable · Telegram |
| `caucion_alert.py` | Monitor `MERV - XMEV - PESOS - 1D/3D` · alerta si bid > 50 y cambio ≥10% |

### Scripts helper

| Módulo | Responsabilidad |
|---|---|
| `get_telegram_chat_id.py` | Obtiene Chat ID consultando `getUpdates` de Telegram |
| `example_arbitrage_usage.py` | Ejemplo práctico del scanner con datos simulados |
| `debug_lecap.py` | Debugging paso a paso de LECAP/BONCAP (TNA, TEA, TEM) |

---

## caucion_quote.py — Referencia rápida

```python
from caucion_quote import fetch_cauciones

raw = asyncio.run(fetch_cauciones(timeout=15.0))
# raw: dict[(moneda, days)] = {bi, of, la, ev}
# moneda: 'ARS' | 'USD'
# price en BI/OF/LA es TNA% directamente (ej: 35.5 → 35.5%)
# BI = tasa colocadora (lender)
# OF = tasa tomadora (borrower)
# EV = volumen efectivo en ARS
```

Plazos: `ARS=[1,2,3,4,5,10,14,21,30,45,60,180]` · `USD=[1,2,3,4,7,14,28,30,45,60,120]`

Si el servidor responde `ERROR "Product ... don't exist"`, el plazo se elimina y se reintenta automáticamente.

---

## Entry points CLI

```bash
python oms_client.py
python caucion_alert.py
python arbitrage_scanner.py
python bond_quote.py AL30D GD30D TSC3O MGCRO
python equity_quote.py
python fx_futures_quote.py
python fx_futures_quote.py 1420
python sinteticos_usd.py
python bcra_client.py
python caucion_quote.py
python get_instruments.py --summary
python test_best_practices.py
```

---

## Modelos de datos OMS (Primary WebSocket)

### SMD Request (cliente → OMS)

```json
{
  "type": "smd",
  "level": 1,
  "entries": ["BI", "OF", "LA", "TV", "CL", "EV", "SE", "IV"],
  "products": [
    {"symbol": "MERV - XMEV - AL30 - CI",   "marketId": "ROFX"},
    {"symbol": "MERV - XMEV - AL30 - 24hs", "marketId": "ROFX"},
    {"symbol": "DLR/ENE26",                  "marketId": "ROFX"},
    {"symbol": "DLR/SPOT",                   "marketId": "ROFX"}
  ],
  "depth": 1
}
```

**Entries:** `BI`=bid · `OF`=offer · `LA`=last · `CL`=cierre · `TV`=vol nominal · `EV`=vol efectivo ARS · `SE`=settlement · `IV`=index value (spot DLR)

### Formato de símbolos

```
Acciones/CEDEARs:  "MERV - XMEV - {TICKER} - {CI|24hs}"
Futuros DLR:       "DLR/{MES}{AÑO2D}"   →  "DLR/ENE26", "DLR/FEB26"
Spot DLR:          "DLR/SPOT"
Caución:           "MERV - XMEV - PESOS - {1D|3D}"
Soberanos D/C:     "MERV - XMEV - AL30D - CI"  (USD MEP)
                   "MERV - XMEV - AL30C - CI"  (USD CCL)
```

### Parsear símbolo

```python
parts = [p.strip() for p in msg['instrumentId']['symbol'].split('-')]
ticker     = parts[2]   # índice 2
settlement = parts[3]   # índice 3
```

### Extraer precio (prioridad estándar)

```python
for key in ('LA', 'SE', 'BI', 'OF'):
    entry = md.get(key)
    if entry is None:
        continue
    price = entry[0]['price'] if isinstance(entry, list) else entry.get('price')
    if price is not None:
        return float(price), key
```

---

## Módulo bond_pricer.py — Referencia rápida

| Clase | Instrumentos | Métodos clave |
|---|---|---|
| `SovereignBondPricer(ticker)` | AL30, GD30, AL35, GD35, AE38, GD38, AL41, GD41… | `tir(price_usd, settle)` · `duration(price_usd, settle)` → `(mac, mod)` |
| `ONPricer(ticker)` | TSC3O, MGCRO, etc. (ON_NY_SCHEDULES) | `tir(price_usd, settle)` · `duration(price_usd, settle)` |
| `FXFuturesCalc()` | Futuros DLR/ROFX | `compute(futures_price, spot, dtm)` → `{tna, tea, tem}` |
| `irr(cashflows)` | función base | `[(t_años, cf), ...]` → tasa (scipy.brentq, Act/365) |

**FX implícito:**
```
CCL = AL30_ARS_price / AL30C_USD_price   (Ley NY)
MEP = AL30_ARS_price / AL30D_USD_price   (Ley AR)
ON base (TSC3O)  → precio en ARS → dividir por CCL
ON sufijo D/C    → precio ya en USD → sin conversión
```

**Convención:** Day-count Act/365 · Settle T+2 · TIR efectiva anual (brentq, tol 1e-10)

---

## Variables de entorno

| Variable | Requerida | Default | Descripción |
|---|---|---|---|
| `OMS_HOST` | Sí | — | Host del OMS sin protocolo |
| `OMS_USER` | Sí | — | Usuario OMS |
| `OMS_PASSWORD` | Sí | — | Contraseña OMS |
| `MD_WS_URL` | No | `wss://{OMS_HOST}` | URL WebSocket si difiere del host |
| `TELEGRAM_BOT_TOKEN` | Para alertas | — | Token del bot de Telegram |
| `TELEGRAM_CHAT_ID` | Para alertas | — | Chat ID destino |
| `TASA_CAUCION_TNA` | No | `35.0` | TNA de la caución (%) |
| `ARANCEL_TOMADORA_TNA` | No | `10.0` | TNA arancel caución tomadora (%) |
| `ARANCEL_COLOCADORA_TNA` | No | `10.0` | TNA arancel caución colocadora (%) |
| `COMISION_BROKER` | No | `0.10` | Comisión del broker (%) |
| `DIAS_LIQ_24H` | No | `1` | Días de liquidación para 24hs |
| `MIN_PROFIT_PERCENTAGE` | No | `0.1` | Rentabilidad mínima para alertar (%) |
| `ALERT_COOLDOWN_SECONDS` | No | `300` | Cooldown entre alertas del mismo ticker |
| `LOG_LEVEL` | No | `INFO` | Nivel de logging |

---

## Mejores prácticas API Primary (límites)

```
/auth/getToken              → 1 request / día
/rest/instruments/all       → 1 request / día
/instruments/detail         → 1 request / instrumento / día
/marketdata/get             → 1 request / segundo (solo cierres)
/data/getTrades             → 1 request / 30 segundos
WebSocket conexiones        → 1 por día (persistente)
WebSocket heartbeat         → ping cada 30s · pong timeout 10s
WebSocket suscripciones     → máx 1000 instrumentos / mensaje
```

---

## Patrones de código recurrentes

### Conectar y suscribir

```python
auth = OMSAuth()
token = await auth.get_token()

async with websockets.connect(
    ws_url,
    additional_headers=[('X-Auth-Token', token)],
    ping_interval=None,
    ping_timeout=None,
) as ws:
    await ws.send(json.dumps({
        'type': 'smd', 'level': 1,
        'entries': ['LA', 'BI', 'OF'],
        'products': instruments,
        'depth': 1,
    }))
    # loop con asyncio.wait_for(ws.recv(), timeout=rem)
```

---

## API FastAPI

### Estructura

```
api/
├── main.py              ← FastAPI app + lifespan
├── state.py             ← AppState singleton (in-memory, asyncio.Lock)
├── persistence.py       ← Snapshot periódico a disco (escritura atómica)
├── routers/
│   ├── snapshot.py      ← GET /api/snapshot  (y GET /api/snapshot/{section})
│   ├── pricer.py        ← GET /api/pricer/{ticker}?price=X|tir=X  (NUEVO)
│   └── ws.py            ← WS /ws/market
└── tasks/
    ├── stream.py        ← Stream WS central · register(instruments, handler)
    ├── bonds.py         ← Soberanos, ONs, LECAP/BONCAP/CER (cada 60s)
    ├── equities.py      ← Acciones/CEDEARs/ETFs (cada 60s) · tickers desde config/tickers.py
    ├── futures.py       ← Futuros DLR + spot (cada 60s)
    ├── caucion.py       ← Cauciones ARS 1D/3D (cada 60s)
    ├── bcra.py          ← CER + dólar oficial (cada 3600s)
    ├── news.py          ← Noticias financieras
    ├── calendar.py      ← Calendario de pagos de renta fija  (NUEVO)
    └── global_tracker.py ← Global market tracker Yahoo Finance (NUEVO, cada 5 min)
```

### Endpoints

| Endpoint | Descripción |
|---|---|
| `GET /api/snapshot` | Todo el estado como JSON |
| `GET /api/snapshot/{section}` | `bonds_usd`, `bonds_pesos`, `equities`, `futures`, `caucion`, `fx_rates`, `global_tracker`, `calendar` |
| `GET /api/pricer/{ticker}?price=X` | TIR, DM, IC desde precio. Soberanos (AL30D, GD35C…) y ONs (TSC3O…). Strip automático D/C para soberanos. |
| `GET /api/pricer/{ticker}?tir=X` | Precio desde TIR |
| `WS /ws/market` | Snapshot completo al cambiar `seq` |

### Shape del snapshot

```json
{
  "bonds_usd":   { "sovereigns": [...], "bopreales": [...], "on_ny": [...], "on_arg": [...] },
  "bonds_pesos": { "lecap": [...], "boncap": [...], "cer": [...] },
  "equities":    { "acciones": [...], "cedears": [...], "etfs": [...] },
  "futures":     { "spot": 1420.5, "settle": "2026-03-06", "contracts": [...] },
  "caucion":     { "MERV - XMEV - PESOS - 1D": { "bid": 35.5, "offer": 36.0, "ev": 1e9 } },
  "fx_rates":    { "mep": 1415.2, "ccl": 1422.8, "dolar_oficial": 1063.0, "cer_index": 1234.5 },
  "calendar":    [{ "date": "2026-04-09", "ticker": "AL30", "tipo_instrumento": "Soberano USD", "moneda": "USD", "coupon": 0.5, "amort": 0.0, "total": 0.5, "tipo_pago": "cupón" }],
  "global_tracker": {
    "Índices": {
      "S&P 500": { "current": 5780.2, "d1": -0.45, "w1": 1.2, "m1": 3.1, "ytd": 5.4, "y1": 22.1, "y3": 48.3, "low52_pct": 15.2, "high52_pct": -2.1, "is_live": true, "delay_note": "Yahoo Finance (~15 min delay)" }
    }
  }
}
```

### global_tracker — detalles

- **Fuente:** Yahoo Finance vía `yfinance` (agregado a requirements.txt)
- **Refresh:** 300s, corre en executor thread para no bloquear event loop
- **61 activos:** MAG 7, índices globales, bonos, commodities, sectores, regiones
- **Métricas:** 1D, 1W, 1M, YTD, 1Y, 3Y + bandas 52W (low/high como % desde precio actual)
- **`is_live`:** `true` si el último bar es hoy
- **`delay_note`:** `"Yahoo Finance (~15 min delay)"` si live, `"Cierre anterior"` si no

### calendar — detalles

`build_calendar_events(cer_today=None)` devuelve pagos futuros de soberanos USD, bopreales, ONs NY/AR, LECAP, BONCAP, LECER, BONCER (TZX clasificado como BONCER).

### Persistencia de snapshot

`api/persistence.py` guarda `.market_snapshot.json` cada 5 min (escritura atómica vía temp+rename). Al reiniciar sirve el cierre anterior hasta que el OMS envíe datos nuevos.

### Bugs corregidos

| Bug | Causa | Fix |
|---|---|---|
| `bonds_pesos` siempre vacío | `_fetch_lecap_pesos` filtraba `if 'error' in d` descartando precios válidos | `if not d: continue` |
| `fx_rates` sin MEP/CCL | `_update_fx_from_sovereign` buscaba `fx_rate` en soberanos | Derivar MEP/CCL desde `on_ny_raw` / `on_arg_raw` |

---

## Archivos de configuración

```
.env                  → credenciales (nunca commitear)
.token_cache.json     → token cacheado (nunca commitear)
.market_snapshot.json → último snapshot de mercado
config/tickers.py     → fuente única de tickers (ACCIONES, CEDEARS, ETFS, SOVEREIGN_BASE)
tickers.csv           → generado por config/tickers.sync_tickers_csv()
requirements.txt      → websockets · aiohttp · numpy · scipy · yfinance · python-dotenv · python-telegram-bot · fastapi · uvicorn
```

---

## Derechos de mercado por tipo de instrumento

| Tipo | Arancel |
|---|---|
| CEDEARs | 0.08% |
| Bonos soberanos | 0.01% |
| Letras | 0.001% |

---

## Flujo de arbitraje CI/24hs

**Caso 1 — Comprar CI / Vender 24hs (Caución Tomadora):**
Compro el título hoy (CI), vendo para mañana (24hs), tomo caución para financiar la compra.

**Caso 2 — Vender 24hs / Comprar CI (Caución Colocadora):**
Vendo para mañana (24hs), compro hoy (CI), coloco en caución el dinero recibido.

**Condición de rentabilidad:** `spread > costo_caucion`

**P&L neto incluye:** comisión broker + derechos de mercado + costo/ganancia de caución.

---

## dashboardMD — Frontend (Next.js)

**Raíz:** `/home/gero/proyects/dashboardMD/`
**Stack:** Next.js 16 · React 19 · TypeScript · Tailwind CSS · shadcn/ui
**Dev:** `pnpm dev` → http://localhost:3000

### Archivos clave

| Archivo | Responsabilidad |
|---|---|
| `app/page.tsx` | Entry point: `useMarketData()` + mappers → props a tabs |
| `lib/api-client.ts` | `fetchSnapshot()` + interfaces TypeScript del backend |
| `lib/ws-client.ts` | `useMarketWebSocket(onUpdate)` — reconexión automática cada 5s |
| `hooks/use-market-data.ts` | REST (mount) + WS (live) → `{ data, status, error, lastUpdated }` |
| `lib/data-mappers.ts` | Única capa de formateo: floats → strings formateados |
| `lib/types.ts` | Tipos del frontend (strings formateados) |

### Arquitectura de datos

```
Backend (Python floats)
  → lib/api-client.ts (SnapshotResponse)
  → lib/data-mappers.ts (formateo)
  → lib/types.ts (strings)
  → components/tabs/ (solo render, sin formateo)
```

**Regla:** los componentes nunca formatean. Todo el formateo ocurre en `data-mappers.ts`.

### Mappers

| Mapper | Input | Output |
|---|---|---|
| `mapMarketHeader(snap)` | `fx_rates` + `futures.contracts` | `MarketData` |
| `mapLecapBoncap(items)` | `bonds_pesos.lecap/.boncap` | `LecapBoncap[]` |
| `mapBonosCER(items)` | `bonds_pesos.cer` | `BonoCER[]` |
| `mapFuturosDolar(contracts)` | `futures.contracts` | `FuturoDolar[]` |
| `mapCauciones(caucion)` | `caucion` dict | `Caucion[]` |
| `mapSoberanos(items)` | `bonds_usd.sovereigns` | `SoberanoUSD[]` |
| `mapBopreales(items)` | `bonds_usd.bopreales` | `Bopreal[]` |
| `mapONs(items)` | `bonds_usd.on_ny/.on_arg` | `ObligacionNegociable[]` |
| `mapAcciones(items)` | `equities.acciones` | `AccionArgentina[]` |
| `mapCedears(items)` | `equities.cedears` | `Cedear[]` |
| `mapETFs(items)` | `equities.etfs` | `ETFArgentino[]` |

```typescript
pct(n, decimals?)   // 0.085 → "8.50%"
num(n, decimals?)   // 60.4  → "60.40"
ars(n)              // 52000 → "52.000"
vol(ev)             // 24939242995 → "ARS 24939.2M"
dateFmt(iso)        // "2026-03-31" → "31/03/26"
dtmFromIso(iso)     // ISO date → días hasta hoy
```

### Componentes de negocio

| Componente | Qué muestra |
|---|---|
| `components/market-header.tsx` | Tipos de cambio, futuros sintético, CER/spot |
| `components/tabs/renta-fija-pesos.tsx` | LECAP+BONCAP, CER, Futuros DLR, Cauciones ARS |
| `components/tabs/renta-fija-usd.tsx` | Soberanos, Bopreales, ONs — con calculadora TIR on-click |
| `components/tabs/renta-variable.tsx` | Acciones, CEDEARs, ETFs |
| `components/tabs/obligaciones-negociables.tsx` | ONs NY + ONs Arg con scroll interno (maxRows=20) + curva de rendimientos |
| `components/market-table.tsx` | Tabla genérica: sorting por columna, scroll interno opcional (`maxRows`) |
| `components/equity-table.tsx` | Variante con colores de variación + sorting por columna |
| `components/rate-calculator.tsx` | Dialog: calcula precio↔TIR |
| `components/bond-yield-curve.tsx` | Curva TIR vs Duration con regresión polinómica (recharts ComposedChart + Scatter) |
| `components/cer-yield-curve.tsx` | Curva CER (BONCER/LECER) con regresión polinómica |
| `components/tabs/global-tracker.tsx` | Tabla global tracker por grupos con retornos y bandas 52W |

### ColumnDef pattern (market-table)

```typescript
interface ColumnDef<T> {
  key: string
  header: string
  accessor: (row: T) => string | number
  align?: 'left' | 'right' | 'center'
  mono?: boolean
  highlighted?: (row: T) => boolean
  clickable?: boolean
  colorize?: (row: T) => boolean   // true=verde, false=rojo
}
```

### Convenciones importantes

- **`"use client"`** en todos los componentes que usan hooks o estado
- Los tabs **no importan datos** — solo reciben props desde `app/page.tsx`
- `market-table`: sorting activado en todas las columnas (click header = desc → asc → sin orden)
- `bond-yield-curve` y `cer-yield-curve` usan `Scatter` (no `Line`) para los puntos — evita el warning de React keys en recharts
- `rate-calculator` recibe `bond: { ticker, tipo, vto, precioActual, vf }` — parsear precio con `parseFloat(str.replace(/[^0-9.-]/g, ''))`
- Fechas del backend en ISO (`YYYY-MM-DD`) → los mappers convierten a `DD/MM/YY`
