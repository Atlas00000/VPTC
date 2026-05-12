//+------------------------------------------------------------------+
//| VPTC.mq5 — Volume Profile + Trend Continuation (Phase 1 engine)   |
//| Single chart/symbol. See concept.md + roadmap.md.                |
//+------------------------------------------------------------------+
#property copyright "2026"
#property link      ""
#property version   "1.01"
#property description "VPTC execution engine: signal / risk / execution modules."

#include "Include/VPTC/Types.mqh"
#include "Include/VPTC/Logger.mqh"
#include "Include/VPTC/Indicators.mqh"
#include "Include/VPTC/VolumeProfile.mqh"
#include "Include/VPTC/Signal.mqh"
#include "Include/VPTC/Risk.mqh"
#include "Include/VPTC/Execution.mqh"

input group "General"
input long                  InpMagic                 = 20260512;
input ENUM_VPT_LOG_LEVEL    InpLogLevel              = VPT_LOG_INFO;
input bool                  InpEnableTrading         = false;
input ENUM_VPT_TRADE_PERM   InpTradePerm             = VPT_PERM_BOTH;

input group "HTF bias"
input bool                  InpHtfAutoMap            = true;
input ENUM_TIMEFRAMES       InpHtfManual             = PERIOD_H1;
input bool                  InpHtfUseRsi             = false;
input double                InpHtfRsiLongMin        = 47.5;
input double                InpHtfRsiShortMax       = 52.5;

input group "Indicators (defaults tuned for M1/M5 sensitivity)"
input int                   InpRsiPeriod             = 9;
input int                   InpMacdFast              = 8;
input int                   InpMacdSlow              = 21;
input int                   InpMacdSignal            = 5;
input int                   InpAtrPeriod             = 10;

input group "Volume profile"
input int                   InpVpLookback            = 64;
input double                InpVpValuePct            = 65.0;

input group "Signal (LTF momentum — lower = more sensitive for longs)"
input double                InpRsiLongMin            = 50.5;
input double                InpRsiShortMax           = 49.5;
input double                InpMacdHistLongMin       = -0.00008;
input double                InpMacdHistShortMax      = 0.00008;
input double                InpRetestTolPoints        = 22.0;
input double                InpVolBreakMult          = 1.12;
input double                InpEmaSlopeMinPoints     = 0.0;

input group "Risk & execution"
input int                   InpMaxSpreadPoints       = 0;
input int                   InpMaxOpenTrades         = 1;
input int                   InpCooldownSeconds       = 0;
input double                InpMinEquity             = 0.0;
input double                InpMinBalance            = 0.0;
input bool                  InpUseRiskPercent        = false;
input double                InpRiskPercent           = 1.0;
input double                InpFixedLots             = 0.01;
input ENUM_VPT_SL_MODE      InpSlMode                = VPT_SL_ATR;
input double                InpFixedSlPoints         = 200.0;
input double                InpAtrSlMult             = 1.35;
input double                InpStructBufPoints        = 5.0;
input double                InpRiskReward            = 2.0;
input bool                  InpUseTakeProfit         = true;
input int                   InpSlippagePoints       = 30;
input bool                  InpAutoAdjustStops       = true;
input int                   InpOrderRetries         = 3;
input int                   InpRetrySleepMs          = 350;

string            g_sym;
ENUM_TIMEFRAMES   g_tf = PERIOD_CURRENT;
ENUM_TIMEFRAMES   g_htf = PERIOD_CURRENT;
SVPTIndHandles    g_ind;
datetime          g_last_bar_open = 0;
datetime          g_last_trade_time = 0;
bool              g_logged_vp_fail = false;
bool              g_logged_ind_fail = false;

ENUM_VPT_LOG_LEVEL VPT_EffectiveLogLevel(void)
  {
   return(InpLogLevel);
  }

int OnInit(void)
  {
   g_sym = _Symbol;
   g_tf  = (ENUM_TIMEFRAMES)_Period;
   g_htf = VPT_ResolveHtf(g_tf, InpHtfAutoMap, InpHtfManual);

   const long mode = SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
   if(mode == SYMBOL_TRADE_MODE_DISABLED)
     {
      Print("[VPTC] INIT_FAIL symbol trade disabled: ", g_sym);
      return(INIT_FAILED);
     }

   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      VPT_Log(VPT_LOG_ERROR, VPT_LOG_INFO, "TERMINAL_TRADE_ALLOWED is false (Algo Trading off?)");

   VPT_IndHandlesClear(g_ind);
   if(!VPT_IndCreate(g_ind, g_sym, g_tf, g_htf, InpRsiPeriod, InpMacdFast, InpMacdSlow, InpMacdSignal,
                    InpAtrPeriod, InpHtfUseRsi))
     {
      Print("[VPTC] INIT_FAIL indicator create");
      return(INIT_FAILED);
     }

   g_last_bar_open = iTime(g_sym, g_tf, 0);
   g_last_trade_time = 0;
   g_logged_vp_fail = false;
   g_logged_ind_fail = false;

   VPT_Log(VPT_LOG_INFO, VPT_EffectiveLogLevel(),
           StringFormat("init ok sym=%s tf=%s htf=%s trading=%s", g_sym, EnumToString(g_tf),
                        EnumToString(g_htf), InpEnableTrading ? "ON" : "OFF"));
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   VPT_IndRelease(g_ind);
  }

void OnTick(void)
  {
   const datetime cur_open = iTime(g_sym, g_tf, 0);
   if(cur_open == 0)
      return;
   if(cur_open == g_last_bar_open)
      return;
   g_last_bar_open = cur_open;

   const ENUM_VPT_LOG_LEVEL logv = VPT_EffectiveLogLevel();
   VPT_Log(VPT_LOG_DEBUG, logv, StringFormat("new_bar_open=%s", TimeToString(cur_open, TIME_DATE | TIME_MINUTES)));

   MqlRates ra[];
   ArraySetAsSeries(ra, true);
   const int need = 130;
   if(CopyRates(g_sym, g_tf, 0, need, ra) < need)
     {
      VPT_Log(VPT_LOG_ERROR, logv, "CopyRates failed");
      return;
     }

   const datetime sig_bar_time = ra[1].time;

   SVPTVpLevels vp;
   if(!VPT_ComputeVpFromRates(ra, 2, InpVpLookback, InpVpValuePct, vp))
     {
      if(!g_logged_vp_fail)
        {
         long sumt = 0, sumr = 0;
         for(int k = 0; k < InpVpLookback && (2 + k) < ArraySize(ra); k++)
           {
            sumt += ra[2 + k].tick_volume;
            sumr += ra[2 + k].real_volume;
           }
         VPT_Log(VPT_LOG_INFO, logv,
                 StringFormat("VP not computed: sum_tick_vol=%s sum_real_vol=%s (flat range or short history).",
                               (string)sumt, (string)sumr));
         g_logged_vp_fail = true;
        }
      VPT_Log(VPT_LOG_DEBUG, logv, "VP not computed");
      return;
     }

   SVPTBarSnap bs;
   if(!VPT_FillBarSnap(g_sym, g_tf, bs))
     {
      VPT_Log(VPT_LOG_ERROR, logv, "bar snap failed");
      return;
     }

   SVPTIndSnapshot ind;
   int ind_fail = 0;
   if(!VPT_IndFillSnapshot(g_ind, g_sym, g_tf, g_htf, ra[1].time, InpHtfUseRsi, ind, ind_fail))
     {
      if(!g_logged_ind_fail)
        {
         const int sh_a = iBarShift(g_sym, g_htf, ra[1].time + (int)PeriodSeconds(g_tf) - 1, false);
         const int sh_b = iBarShift(g_sym, g_htf, ra[1].time, false);
         const int bc = BarsCalculated(g_ind.ema20_htf);
         VPT_Log(VPT_LOG_INFO, logv,
                 StringFormat("Ind snapshot fail_tag=%d iBarShift(end)=%d iBarShift(open)=%d BarsCalculated(HTF_EMA20)=%d m5_bar=%s htf=%s (10=iBarShift 11=HTF_warmup 20-23=HTF_copy)",
                               ind_fail, sh_a, sh_b, bc, TimeToString(ra[1].time, TIME_DATE | TIME_MINUTES), EnumToString(g_htf)));
         g_logged_ind_fail = true;
        }
      VPT_Log(VPT_LOG_DEBUG, logv, "indicator snapshot failed");
      return;
     }

   const double point = SymbolInfoDouble(g_sym, SYMBOL_POINT);
   const double tol = InpRetestTolPoints * point;

   const ENUM_VPT_SIGNAL sig = VPT_EvaluateSignal(ind, bs, vp, InpHtfUseRsi,
                                                  InpHtfRsiLongMin, InpHtfRsiShortMax,
                                                  tol, InpVolBreakMult, InpEmaSlopeMinPoints, point,
                                                  InpRsiLongMin, InpRsiShortMax,
                                                  InpMacdHistLongMin, InpMacdHistShortMax);

   if(sig == VPT_SIG_NONE)
     {
      VPT_Log(VPT_LOG_DEBUG, logv, "no signal");
      return;
     }

   VPT_Log(VPT_LOG_INFO, logv, StringFormat("signal=%s bar=%s", sig == VPT_SIG_BUY ? "BUY" : "SELL",
                                            TimeToString(sig_bar_time, TIME_DATE | TIME_MINUTES)));

   string rsn = "";
   if(!VPT_CheckEquity(InpMinEquity, InpMinBalance, rsn))
     {
      VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip: %s", rsn));
      return;
     }
   if(!VPT_CheckSpread(g_sym, InpMaxSpreadPoints, "spread", logv, rsn))
      return;

   if(!VPT_CheckCooldown(TimeCurrent(), g_last_trade_time, InpCooldownSeconds, rsn))
     {
      VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip: %s", rsn));
      return;
     }

   SVPTPositionScan pos;
   VPT_ScanPositions(g_sym, InpMagic, pos);

   if(VPT_IsHedgingAccount())
     {
      if(sig == VPT_SIG_BUY && pos.has_sell)
        {
         VPT_Log(VPT_LOG_INFO, logv, "skip: hedging opposite SELL exists");
         return;
        }
      if(sig == VPT_SIG_SELL && pos.has_buy)
        {
         VPT_Log(VPT_LOG_INFO, logv, "skip: hedging opposite BUY exists");
         return;
        }
     }

   if(!VPT_AllowNewEntry(sig, InpTradePerm, pos, InpMaxOpenTrades, rsn))
     {
      VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip: %s", rsn));
      return;
     }

   if(!InpEnableTrading)
     {
      VPT_Log(VPT_LOG_INFO, logv, "dry_run InpEnableTrading=false (no order sent)");
      return;
     }

   const ENUM_ORDER_TYPE otyp = (sig == VPT_SIG_BUY ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double entry = SymbolInfoDouble(g_sym, (sig == VPT_SIG_BUY ? SYMBOL_ASK : SYMBOL_BID));
   if(entry <= 0.0)
     {
      VPT_Log(VPT_LOG_ERROR, logv, "bid/ask read fail");
      return;
     }

   double sl = 0.0, tp = 0.0;
   if(sig == VPT_SIG_BUY)
     {
      if(!VPT_BuildStopsLong(InpSlMode, entry, ind.atr_1, vp.vah, InpFixedSlPoints, InpAtrSlMult,
                            InpStructBufPoints, point, sl, tp, InpRiskReward, InpUseTakeProfit, rsn))
        {
         VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip build_stops long: %s", rsn));
         return;
        }
     }
   else
     {
      if(!VPT_BuildStopsShort(InpSlMode, entry, ind.atr_1, vp.val, InpFixedSlPoints, InpAtrSlMult,
                             InpStructBufPoints, point, sl, tp, InpRiskReward, InpUseTakeProfit, rsn))
        {
         VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip build_stops short: %s", rsn));
         return;
        }
     }

   if(!VPT_AdjustStopsToTradeLevels(g_sym, otyp, entry, sl, tp, InpAutoAdjustStops, logv, rsn))
     {
      VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip stops_level: %s", rsn));
      return;
     }

   double lots = 0.0;
   if(!VPT_CalcLots(g_sym, otyp, entry, sl, InpUseRiskPercent, InpRiskPercent, InpFixedLots, lots, rsn))
     {
      VPT_Log(VPT_LOG_INFO, logv, StringFormat("skip lots: %s", rsn));
      return;
     }

   if(!VPT_ExecuteMarket(sig, g_sym, lots, sl, tp, InpMagic, InpSlippagePoints, InpOrderRetries,
                        InpRetrySleepMs, logv, rsn))
      return;

   g_last_trade_time = TimeCurrent();
  }
