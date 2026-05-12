# VPTC Phase 1 — Build Roadmap (Execution Engine Only)

This roadmap implements the **automated execution engine** described in `concept.md`: single chart/symbol, modular **signal / risk / execution** layers, and the answered gap spec (closed-bar logic, VP rolling profile, HTF rules, hedging/netting checks, retries, logging levels). **Strategy research, optimization sweeps, and formal validation are out of scope here** (you own testing).

---

## Principles (avoid overengineering)

- **Ship vertical slices**: each week ends with **one full compile** of the same EA project (`F7` once), then you attach or run Strategy Tester. No “half-include” weeks that do not build.
- **One master execution gate**: keep an input such as `InpEnableTrading` (default **false** in early weeks, **true** only when you deliberately want orders). Until execution is wired, the EA still runs and logs; it never sends orders unless the gate and all risk checks pass.
- **No new scope**: no session engines, portfolios, multi-symbol routers, AI, trailing grids, partials, CSV analytics pipelines, or generic plugin frameworks. Only what Phase 1 needs to evaluate the spec and send **market** orders with **basic** risk.
- **Prefer boring code**: plain functions and structs, one responsibility per `.mqh`, minimal abstraction. Add a second `.mqh` when a file grows, not “because architecture.”
- **Defer polish that does not change behavior**: fancy dashboards, extensive i18n, and deep refactors wait until the engine is correct.

---

## Phase 1 — In scope vs out of scope

| In scope | Out of scope (Phase 1) |
|----------|-------------------------|
| Indicator reads (LTF + configurable HTF), rolling VP (POC/VAH/VAL, 70% VA, bar rules per `concept.md`) | Session/time-window filters, news filters, discretionary discretion |
| Signal evaluation (long/short tree, conflicts → skip) | Multi-symbol scan, correlation, portfolio allocation |
| Risk: fixed/risk-based lots, SL/TP modes, RR, spread, slippage, max trades, cooldown, magic, equity floor, buy/sell permissions | Adaptive optimization, ML, “smart” auto-tuning |
| Execution: market orders, `OrderCheck`-style validation, retries per spec, new-bar / first-tick semantics | Pending order grids, pyramiding, partials, advanced TSM |
| State: `lastProcessedBarTime`, `HasOpenPosition(symbol, magic)`, hedging rules | Cross-EA coordination, centralized trade DB |
| Logging levels (OFF / ERROR / INFO / DEBUG) per `concept.md` | Heavy per-tick file logging, rotating journals (optional later only) |

---

## Definition of done (Phase 1 completion)

- EA compiles with **no** missing includes; runs on chart symbol/timeframe only.
- On each **new LTF bar** (first tick): read indicators + VP + HTF bias; evaluate signal; if signal + risk allow and `InpEnableTrading` is true, send **one** market order with SL/TP; otherwise log rejection reason at appropriate level.
- Duplicate bar execution prevented (`lastProcessedBarTime` or equivalent).
- Netting and hedging rules enforced per `concept.md` (including block opposite side when EA position exists).
- Retry and fatal-skip behavior matches `concept.md`; invalid stops handled (adjust once or skip).
- You can hand off to your own testing process with a **single** compile before each test cycle (no dependency on multi-step manual merges mid-week).

---

## Suggested layout (keep stable all weeks)

Place under `MQL5/Experts/VPTC/` (adjust only if your terminal tree differs):

- `VPTC.mq5` — `OnInit` / `OnDeinit` / `OnTick` orchestration only  
- `Include/VPTC/Types.mqh` — enums, structs (signal result, trade plan)  
- `Include/VPTC/Config.mqh` — inputs (or keep inputs in `.mq5` Week 1, move later if preferred)  
- `Include/VPTC/Logger.mqh` — log level gating  
- `Include/VPTC/Indicators.mqh` — handles, `Copy*` accessors  
- `Include/VPTC/VolumeProfile.mqh` — rolling VP math  
- `Include/VPTC/Signal.mqh` — boolean tree + conflict rule  
- `Include/VPTC/Risk.mqh` — sizing, limits, `HasOpenPosition`  
- `Include/VPTC/Execution.mqh` — `CTrade`, retries, order build  

Add files only when the week’s work needs them; **empty stubs with valid signatures are allowed** as long as the project compiles.

---

## Weekly implementation (compile once, then test)

**How to use this:** at the end of each week, open MetaEditor, press **Compile once**. Fix only what the compiler requires before you call the week “done.” Then run your tester/chart run with the week’s **testing notes**. Do not start the next week until compile is clean.

**Global rule:** `InpEnableTrading` (or equivalent) stays **false** until **Week 5** unless you explicitly want live/tester orders earlier.

---

### Week 1 — Scaffolding and bar clock

**Goal:** EA attaches, survives init/deinit, recognizes new bars, logs at INFO/DEBUG, **never** calls `OrderSend`.

**Work**

- Create `VPTC.mq5` + `Include/VPTC/*.mqh` skeletons (`Types`, `Logger`, minimal `Config` or inputs in `.mq5`).
- Implement new-bar detection and store `lastProcessedBarTime` (or bar `time[]` index) **without** strategy logic yet.
- Inputs: symbol is chart-only (no multi-symbol); magic number; log level; `InpEnableTrading` (default false).
- `OnInit`: validate symbol tradable, chart period readable; fail fast with clear `Print` if not.

**Compile once → test**

- Visual mode / chart: confirm “new bar” log only once per bar at DEBUG.
- Toggle log level and confirm noise stays bounded (no per-tick spam).

**Stop here if:** compile errors or init failures — fix before Week 2.

---

### Week 2 — Indicator layer (no signal composition)

**Goal:** All **standard** indicators required by the spec are created, buffers copied, and values are available for **closed bar `[1]`** (and HTF series for bias), still **no orders**.

**Work**

- `Indicators.mqh`: EMA20/EMA50 on LTF; same on HTF symbol/period per inputs; RSI(14); MACD main/signal; ATR if SL mode needs it; tick volume for breakout rule and rolling average window (per `concept.md`).
- Release handles in `OnDeinit`.
- Optional DEBUG line on new bar: dump a **single** line of key values for sanity.

**Compile once → test**

- Strategy Tester, DEBUG on: spot-check a few bars that buffers are non-empty and HTF aligns with your manual chart (same inputs).

**Stop here if:** any handle invalid or wrong buffer indexing — fix before VP.

---

### Week 3 — Rolling volume profile + HTF bias helper

**Goal:** POC/VAH/VAL from **rolling** lookback (default 100, configurable), **70%** VA, recalc only on **new closed LTF bar**; HTF bias function per `concept.md` (manual HTF + optional table fallback). Still **no** combined entry signal and **no** orders.

**Work**

- `VolumeProfile.mqh`: implement profile from tick volume over last *N* closed bars; export POC/VAH/VAL + “two consecutive closes” helpers if you keep that in VP vs signal (pick one module and stay consistent).
- HTF mapping table + input override as in `concept.md`.
- Unit-style sanity: impossible geometry (e.g. VAL > VAH) should assert/log and fail safe.

**Compile once → test**

- DEBUG: print VAH/POC/VAL once per bar; compare a few hand-checked moments on chart (rough eyeball is enough for engineering sanity).

---

### Week 4 — Signal engine only (log decisions)

**Goal:** Full **long/short** boolean tree, volume breakout rule, retest + tolerance, conflict → **no trade**, all on **closed-bar** rules and **first tick of next bar** intent (store intent; do not send). **`InpEnableTrading` remains false.**

**Work**

- `Signal.mqh`: pure functions: inputs = indicator snapshot + VP levels + bar OHLC/volume; output = `NONE` / `BUY` / `SELL` + optional bitmask for DEBUG.
- Enforce max one evaluation per bar using `lastProcessedBarTime`.
- On new bar: if the **just-closed** bar completes the signal tree, set internal **pending direction** for **next** bar’s first tick (still **no** `OrderSend` this week).
- Log at DEBUG: e.g. `PENDING BUY for bar open` so you can verify sequencing before Week 5 wires the send.

**Compile once → test**

- Tester with DEBUG: journal should show stable decisions, no duplicate signals on same bar, conflicts skipped.

---

### Week 5 — Risk + execution (orders behind the gate)

**Goal:** Complete **risk** validation and **market** order path with SL/TP per `concept.md`, retries, spread/slippage, equity checks, `HasOpenPosition`, hedging rules, invalid stop handling. **`InpEnableTrading` may be set true** only when you are ready for tester orders.

**Work**

- `Risk.mqh`: lots (fixed / risk-%), SL/TP computation modes, RR, cooldown, max positions, permissions, freeze/stop-level adjustment attempt + skip.
- `Execution.mqh`: build request, validate, send with retry loop; respect **first tick of new bar** for releasing pending signal from Week 4.
- Wire: `OnTick` → new bar → (optional pending from prior signal) → risk → `OrderSend` if allowed.

**Compile once → test**

- Start with `InpEnableTrading=false`: confirm journal shows “would send” or silent skip with reasons.
- Then single manual run with **true** in tester (visual) on one symbol: verify one position cap and opposite-side block on hedging if applicable.

---

### Week 6 — Integration hardening and Phase 1 completion

**Goal:** Production-minimal **hardening** only: no new features. Same compile contract.

**Work**

- Align all rejection paths with concise INFO logs; DEBUG only in tester per policy.
- Double-check: magic filtering, symbol only, conflict skip, `lastProcessedBarTime`, error code logging on failures.
- Remove dead code and temporary `Print` spam; document inputs in one short header comment block in `.mq5` (optional, keep brief).

**Compile once → test**

- Full dry run (trading off): long run should not leak memory or handles (attach/detach repeatedly).
- Full live contract run in tester with trading on: small lot, one symbol, consistent with your testing plan.

**Phase 1 complete** when Definition of done (above) is satisfied.

---

## If you slip a week (do not overengineer recovery)

- **Never** add “helper frameworks” to catch up. Drop optional DEBUG embellishments first.
- If VP is late: keep Week 4 signal using **placeholder** VAH/VAL from a simple fixed test input only inside tester — **not** in mainline — or postpone signal week; do not fork two EAs.
- If time is tight: Weeks 4–5 may merge **once**, still ending with **one** compile; do not split execution across three partial states.

---

## Quick reference — weekly artifact

| Week | Compiles | Sends orders | Primary risk |
|------|----------|--------------|--------------|
| 1 | Yes | No | Init / bar detection wrong |
| 2 | Yes | No | Wrong buffer index / HTF mismatch |
| 3 | Yes | No | VP levels incorrect vs spec |
| 4 | Yes | No (log only) | Signal drift / duplicate bar |
| 5 | Yes | When gate true | Order / SL-TP / netting |
| 6 | Yes | When gate true | Logging noise, edge skips |

---

## Related document

- Full trading and engine spec: `concept.md`
