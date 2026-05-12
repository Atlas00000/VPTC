We are building an MT5 Expert Advisor (EA) centred around the following trading concept and system architecture:
[Volume Profile + Trend Continuation Stack
(Institutional Acceptance Continuation)
Core Behavioral Edge
Markets trend when price:
accepts above value,
builds volume at higher prices,
and continues auctioning upward.
Volume Profile reveals:
where institutions accepted value.

Indicator Blend
Structure Layer
Volume Profile
POC
VAH / VAL
Trend Layer
EMA 20 / EMA 50
HTF bias
Momentum Layer
RSI > 50
MACD histogram positive
Confirmation Layer
High-volume breakout
Acceptance above VAH
Retest hold

Entry Logic
Long Example
Price breaks above VAH
Volume builds above value area
EMA slope bullish
RSI above 55
Retest of VAH holds
→ Long continuation trade

Core Identity
This system captures:
institutional value migration during trend expansion.

Best Conditions
trending sessions
strong directional days
futures / indices / crypto

Weakness
failed auctions
rotational markets
false acceptance

]
Current Development Scope (Phase 1):
The focus right now is strictly on building the automated execution engine based on the selected indicators and signal logic. We are intentionally keeping the system lightweight and modular at this stage.
Important:
Do NOT introduce advanced filtering, AI layers, session filters, portfolio management, adaptive optimisation, or overengineered logic yet.
Do NOT add unnecessary complexity outside the core execution workflow.
The goal is simply to automate trade execution reliably using the selected indicators and trading conditions.
Core Objective:
Build a configurable execution engine capable of:
Reading indicator values and market conditions in real time
Evaluating entry conditions
Executing buy/sell trades automatically
Managing basic trade risk
Providing clean parameter configuration for optimization and future scaling
Execution Engine Requirements:
Configurable indicator inputs
Configurable entry conditions
Buy/sell execution logic
Support for market orders initially
Clean order validation before execution
Low-latency and lightweight processing
Modular architecture for future expansion
Basic Risk Management & Position Sizing:
Include foundational risk and trade management features only, such as the following:
Fixed lot size input
Optional risk-based position sizing (% (risk per trade)
Stop Loss (fixed points/pips or ATR-based if applicable)
Take Profit configuration
Risk-to-reward ratio support
Maximum spread filter
Slippage control
Maximum simultaneous open trades
Basic cooldown between trades
Magic number management
Equity/balance safety checks
Configurable trading permissions (buy only / sell only / both)
One Symbol vs Multi-Symbol
Use:
Single symbol
Single timeframe
Based strictly on the current chart
This is the correct decision for Phase 1.
Benefits:
Simpler execution flow
Easier debugging
Lower CPU usage
Cleaner state management
More reliable order tracking
Avoids synchronization complexity
Architecture assumption:
One EA instance per chart
One symbol context
One timeframe context
Avoid for now:
multi-symbol scanning
centralized portfolio engine
cross-chart communication
symbol routing
correlation logic
Future extensibility:
Your modular structure should still isolate the following:
signal engine
execution engine
risk engine
This makes future multi-symbol expansion possible without rewriting the core.
The EA should:
Be modular and extensible
Use clean separation of concerns
Support future integration of:
filters
session logic
AI optimization
volatility layers
portfolio controls
advanced trade management
multi-strategy routing
Architecture Goals:
Clean and maintainable codebase
Production-style folder structure
Clear module responsibilities
Configurable engine design
Scalable architecture without premature complexity
High execution reliability
Easy debugging and testing
Suggested Focus Areas:
Signal evaluation pipeline
Indicator management system
Trade execution module
Risk management module
Position sizing engine
Configuration/input management
Logging and debugging utilities
State and trade tracking
What I need from you:
Design the execution engine architecture
Define module responsibilities and execution workflow
Recommend an MT5 production-grade folder structure
Suggest industry best practices for EA development
Keep implementation practical, scalable, and efficient
Avoid unnecessary abstraction or feature creep
Prioritize configurability, maintainability, and execution reliability
The current objective is NOT strategy perfection or advanced intelligence.
The objective is building a strong, configurable execution foundation first.


Gap Answered
* **Formal signal spec (Long / Short Boolean tree)**

  * **Long Bias**

    * `Close[1] > EMA20[1]`
    * `EMA20[1] > EMA50[1]`
    * EMA slope bullish:

      * `EMA20[1] > EMA20[2]`
      * Optional stronger slope filter:

        * `(EMA20[1] - EMA20[2]) >= MinSlopePoints`
    * RSI confirmation:

      * `RSI(14)[1] >= 55`
    * MACD confirmation:

      * MACD histogram > 0
      * Histogram defined as:

        * `MACD Main - Signal`
      * Use closed bar only:

        * `Histogram[1] > 0`
    * Volume Profile acceptance:

      * `Close[1] > VAH`
    * Breakout confirmation:

      * breakout candle closes above VAH
    * Retest hold:

      * low of retest candle touches or slightly penetrates VAH
      * candle closes back above VAH
    * Final long trigger:

      * all conditions true on closed candle
  * **Short Bias**

    * Mirror logic:

      * `Close[1] < EMA20[1]`
      * `EMA20[1] < EMA50[1]`
      * `EMA20[1] < EMA20[2]`
      * `RSI(14)[1] <= 45`
      * MACD histogram < 0
      * `Close[1] < VAL`
      * breakdown below VAL
      * retest rejection from VAL
  * **Signal hierarchy**

    * Structure → Momentum → Acceptance → Breakout → Retest → Entry

---

* **Volume profile spec**

  * **Source**

    * Use custom lightweight rolling Volume Profile module initially
    * Avoid dependency on external marketplace indicators
    * Tick volume acceptable for Phase 1
  * **Profile period**

    * Rolling lookback:

      * default = last 100 bars
      * configurable input
  * **Value Area**

    * Standard:

      * 70% value area
  * **POC / VAH / VAL update**

    * Recalculate only on new closed candle
    * No intrabar recalculation
  * **Acceptance definition**

    * Long:

      * minimum 2 consecutive closes above VAH
    * Short:

      * minimum 2 consecutive closes below VAL
  * **Retest hold detection**

    * Long:

      * candle low touches VAH ± tolerance
      * candle closes above VAH
    * Short:

      * candle high touches VAL ± tolerance
      * candle closes below VAL
  * **Tolerance**

    * configurable:

      * e.g. 5–10 points

---

* **Volume breakout rule**

  * Use tick volume
  * Breakout candle:

    * candle that closes outside VAH/VAL
  * Volume confirmation:

    * `Volume[1] > AvgVolume * Multiplier`
  * Comparison window:

    * average of last 20 bars
  * Default multiplier:

    * `1.5x`
  * Long breakout:

    * close above VAH + high volume
  * Short breakout:

    * close below VAL + high volume

---

* **HTF bias**

  * Avoid ambiguous dynamic “one TF above” logic
  * **Deterministic default mapping** (auto-map fallback when enabled):

    * `M1  → M5`
    * `M5  → M15`
    * `M15 → H1`
    * `M30 → H4`
    * `H1  → H4`
    * `H4  → D1`
    * `D1  → W1`
    * `W1  → MN1`
    * `MN1 → MN1`
  * **Implementation**

    * configurable HTF input (primary)
    * optional auto-map fallback from chart period using the table above
  * **Phase 1 recommendation**

    * keep HTF manually configurable for testing flexibility
  * HTF rules:

    * EMA20 > EMA50
    * price above EMA20
    * optional RSI > 50
  * Interaction with LTF entries:

    * HTF bias REQUIRED
    * LTF entries only allowed in HTF direction
  * Phase 1 simplicity:

    * single HTF only
    * no multi-HTF stacking

---

* **Entry timing**

  * New-bar execution only
  * Use closed candles only
  * Prevent intrabar signal noise
  * Max one signal per bar
  * **Duplicate prevention**

    * store `lastProcessedBarTime` (or equivalent) so the same signal bar is not acted on twice
  * Conflict rules:

    * if both long and short somehow validate:

      * skip trade entirely
      * prioritize safety over ambiguity
  * **Entry timing semantics**

    * “Execute at open of next candle” in MT5 means:

      * execute on the **first tick of the newly formed bar**
      * not a guaranteed exact broker “open” timestamp
    * Document explicitly as:

      * `New-bar detection → execute on first incoming tick of newly formed candle`
    * **Sequence**

      * confirmation candle closes on bar *N*
      * execution on first tick of bar *N+1* (next candle after that close)

---

* **SL / TP mapping**

  * **SL modes**

    * Fixed points/pips
    * ATR-based
    * Structure-based
  * **Long SL anchors**

    * below VAH
    * below retest swing low
    * or ATR distance from entry
  * **Short SL anchors**

    * above VAL
    * above retest swing high
    * or ATR distance
  * **TP modes**

    * fixed RR:

      * 1:1.5
      * 1:2
      * 1:3
    * fixed points optional
  * **Broker stop/freeze handling**

    * validate:

      * minimum stop distance
      * freeze levels
      * spread before sending order
    * auto-adjust invalid SL/TP if within tolerance
    * otherwise skip trade
  * **Partial closes**

    * none in Phase 1
    * full close only
  * **Trailing stop**

    * optional later
    * not required now

---

* **Position model**

  * One active position per symbol
  * No scaling
  * No pyramiding
  * No grid logic
  * No martingale
  * Assumption:

    * works on both:

      * netting accounts
      * hedging accounts
  * **Netting accounts**

    * naturally supports:

      * one position per symbol
  * **Hedging accounts**

    * explicitly prevent opposite coexistence for EA-managed trades
  * **Required checks** (filter positions by):

    * symbol
    * magic number
    * position type
  * **Rules**

    * if BUY exists → block SELL
    * if SELL exists → block BUY
    * if any EA-managed position exists on the symbol → skip new entries (no pyramiding / no add-ons in Phase 1)
  * **Recommended helper**

    * `HasOpenPosition(symbol, magic)` (or equivalent) centralizing the above
  * Internal logic:

    * EA should avoid opening duplicate directional positions

---

* **Error and retry policy**

  * Retryable errors:

    * requotes
    * trade context busy
    * temporary server delays
  * Retry count:

    * max 3 attempts
  * Retry delay:

    * 250–500ms
  * Invalid stops:

    * attempt recalculation once
    * if still invalid → skip trade
  * Fatal skip conditions:

    * spread too high
    * insufficient margin
    * invalid lot size
    * market closed
    * conflicting state
  * Always log:

    * error code
    * symbol
    * attempted parameters

---

* **Logging policy**

  * **Live logging**

    * concise operational logs only
    * signal detected
    * trade opened
    * trade closed
    * execution errors
  * **Tester logging**

    * verbose mode enabled
    * include:

      * indicator values
      * signal tree state
      * SL/TP calculations
      * rejection reasons
  * **Log volume control**

    * configurable debug levels:

      * OFF
      * ERROR
      * INFO
      * DEBUG
  * VPS protection:

    * avoid per-tick spam logging
    * log only:

      * new bar
      * signal state changes
      * trade actions
      * critical failures
  * Optional:

    * rotating CSV trade journal later for analytics
