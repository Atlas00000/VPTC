//+------------------------------------------------------------------+
//| Risk.mqh — sizing, guards, position scan                          |
//+------------------------------------------------------------------+
#ifndef VPTC_RISK_MQH
#define VPTC_RISK_MQH

#include "Types.mqh"
#include "Logger.mqh"

struct SVPTPositionScan
  {
   bool              has_buy;
   bool              has_sell;
   int               count_magic;
  };

void VPT_ScanPositions(const string sym,const long magic,SVPTPositionScan &out)
  {
   ZeroMemory(out);
   const int total = PositionsTotal();
   for(int i = 0; i < total; i++)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(!PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) != sym)
         continue;
      if((long)PositionGetInteger(POSITION_MAGIC) != magic)
         continue;
      out.count_magic++;
      const long typ = PositionGetInteger(POSITION_TYPE);
      if(typ == POSITION_TYPE_BUY)
         out.has_buy = true;
      else if(typ == POSITION_TYPE_SELL)
         out.has_sell = true;
     }
  }

bool VPT_IsHedgingAccount(void)
  {
   return((ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE) ==
          ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
  }

bool VPT_HasOpenPosition(const string sym,const long magic)
  {
   SVPTPositionScan s;
   VPT_ScanPositions(sym, magic, s);
   return(s.count_magic > 0);
  }

bool VPT_AllowNewEntry(const ENUM_VPT_SIGNAL sig,const ENUM_VPT_TRADE_PERM perm,
                      const SVPTPositionScan &p,const int max_open,string &reason)
  {
   reason = "";
   if(max_open > 0 && p.count_magic >= max_open)
     {
      reason = "max_positions_or_existing";
      return(false);
     }
   if(sig == VPT_SIG_BUY && perm == VPT_PERM_SELL)
     {
      reason = "perm_sell_only";
      return(false);
     }
   if(sig == VPT_SIG_SELL && perm == VPT_PERM_BUY)
     {
      reason = "perm_buy_only";
      return(false);
     }
   return(true);
  }

bool VPT_CheckSpread(const string sym,const int max_spread_points,const string ctx,
                    ENUM_VPT_LOG_LEVEL loglvl,string &reason)
  {
   reason = "";
   if(max_spread_points <= 0)
      return(true);
   const int sp = (int)SymbolInfoInteger(sym, SYMBOL_SPREAD);
   if(sp > max_spread_points)
     {
      reason = StringFormat("spread %d > max %d", sp, max_spread_points);
      VPT_Log(VPT_LOG_INFO, loglvl, StringFormat("%s: %s", ctx, reason));
      return(false);
     }
   return(true);
  }

bool VPT_CheckEquity(const double min_equity,const double min_balance,string &reason)
  {
   reason = "";
   const double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   const double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   if(min_equity > 0.0 && eq < min_equity)
     {
      reason = "equity_below_min";
      return(false);
     }
   if(min_balance > 0.0 && bal < min_balance)
     {
      reason = "balance_below_min";
      return(false);
     }
   return(true);
  }

bool VPT_CheckCooldown(const datetime now,const datetime last_trade,const int cooldown_sec,
                      string &reason)
  {
   reason = "";
   if(cooldown_sec <= 0)
      return(true);
   if(last_trade == 0)
      return(true);
   if(now < last_trade + cooldown_sec)
     {
      reason = "cooldown";
      return(false);
     }
   return(true);
  }

double VPT_NormalizeVolume(const string sym,double lots)
  {
   double vmin, vmax, vstep;
   if(!SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN, vmin))
      vmin = 0.01;
   if(!SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX, vmax))
      vmax = 100.0;
   if(!SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP, vstep))
      vstep = 0.01;
   lots = MathMax(vmin, MathMin(vmax, lots));
   const int digits = (int)MathCeil(-MathLog10(vstep));
   const int d = (digits < 0 ? 2 : digits);
   lots = NormalizeDouble(MathFloor(lots / vstep + 1e-12) * vstep, d);
   if(lots < vmin)
      lots = vmin;
   return(lots);
  }

bool VPT_CalcLots(const string sym,const ENUM_ORDER_TYPE typ,const double entry,
                 const double sl,const bool use_risk_pct,const double risk_pct,
                 const double fixed_lots,double &out_lots,string &reason)
  {
   reason = "";
   out_lots = fixed_lots;
   if(!use_risk_pct)
     {
      out_lots = VPT_NormalizeVolume(sym, fixed_lots);
      if(out_lots <= 0.0)
        {
         reason = "invalid_fixed_lot";
         return(false);
        }
      return(true);
     }

   const double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   const double risk_money = equity * (risk_pct / 100.0);
   if(risk_money <= 0.0)
     {
      reason = "risk_money_nonpositive";
      return(false);
     }

   double profit_per_lot = 0.0;
   if(!OrderCalcProfit(typ, sym, 1.0, entry, sl, profit_per_lot))
     {
      reason = "OrderCalcProfit_failed";
      return(false);
     }
   const double abs_pp = MathAbs(profit_per_lot);
   if(abs_pp < 1e-8)
     {
      reason = "profit_per_lot_near_zero";
      return(false);
     }

   out_lots = risk_money / abs_pp;
   out_lots = VPT_NormalizeVolume(sym, out_lots);
   if(out_lots <= 0.0)
     {
      reason = "normalized_lot_zero";
      return(false);
     }
   return(true);
  }

bool VPT_BuildStopsLong(const ENUM_VPT_SL_MODE sl_mode,const double entry,const double atr,
                       const double vp_vah,const double fixed_sl_pts,const double atr_mult,
                       const double struct_buf_pts,const double point,
                       double &sl,double &tp,const double rr,const bool want_tp,
                       string &reason)
  {
   reason = "";
   sl = 0.0;
   tp = 0.0;

   double cand_sl = entry - fixed_sl_pts * point;
   if(sl_mode == VPT_SL_ATR)
      cand_sl = entry - atr * atr_mult;
   else if(sl_mode == VPT_SL_STRUCTURE)
      cand_sl = MathMin(entry - point, vp_vah - struct_buf_pts * point);

   sl = cand_sl;
   if(want_tp && rr > 0.0)
     {
      const double risk = entry - sl;
      if(risk <= 0.0)
        {
         reason = "invalid_long_sl_vs_entry";
         return(false);
        }
      tp = entry + risk * rr;
     }
   return(true);
  }

bool VPT_BuildStopsShort(const ENUM_VPT_SL_MODE sl_mode,const double entry,const double atr,
                        const double vp_val,const double fixed_sl_pts,const double atr_mult,
                        const double struct_buf_pts,const double point,
                        double &sl,double &tp,const double rr,const bool want_tp,
                        string &reason)
  {
   reason = "";
   sl = 0.0;
   tp = 0.0;

   double cand_sl = entry + fixed_sl_pts * point;
   if(sl_mode == VPT_SL_ATR)
      cand_sl = entry + atr * atr_mult;
   else if(sl_mode == VPT_SL_STRUCTURE)
      cand_sl = MathMax(entry + point, vp_val + struct_buf_pts * point);

   sl = cand_sl;
   if(want_tp && rr > 0.0)
     {
      const double risk = sl - entry;
      if(risk <= 0.0)
        {
         reason = "invalid_short_sl_vs_entry";
         return(false);
        }
      tp = entry - risk * rr;
     }
   return(true);
  }

bool VPT_AdjustStopsToTradeLevels(const string sym,const ENUM_ORDER_TYPE typ,
                                 const double entry,double &sl,double &tp,
                                 const bool auto_adjust,const ENUM_VPT_LOG_LEVEL loglvl,
                                 string &reason)
  {
   reason = "";
   const double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   const int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   const int stops = (int)SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL);
   const int freeze = (int)SymbolInfoInteger(sym, SYMBOL_TRADE_FREEZE_LEVEL);
   const double min_pts = (double)MathMax(stops, freeze);
   const double min_dist = min_pts * point;

   if(min_dist <= 0.0)
      return(true);

   bool changed = false;
   if(typ == ORDER_TYPE_BUY)
     {
      if(entry - sl < min_dist)
        {
         if(!auto_adjust)
           {
            reason = "sl_too_close_buy";
            return(false);
           }
         sl = entry - min_dist;
         changed = true;
        }
      if(tp > 0.0 && tp - entry < min_dist)
        {
         if(!auto_adjust)
           {
            reason = "tp_too_close_buy";
            return(false);
           }
         tp = entry + min_dist;
         changed = true;
        }
     }
   else
     {
      if(sl - entry < min_dist)
        {
         if(!auto_adjust)
           {
            reason = "sl_too_close_sell";
            return(false);
           }
         sl = entry + min_dist;
         changed = true;
        }
      if(tp > 0.0 && entry - tp < min_dist)
        {
         if(!auto_adjust)
           {
            reason = "tp_too_close_sell";
            return(false);
           }
         tp = entry - min_dist;
         changed = true;
        }
     }

   sl = NormalizeDouble(sl, digits);
   if(tp > 0.0)
      tp = NormalizeDouble(tp, digits);

   if(changed)
      VPT_Log(VPT_LOG_INFO, loglvl, "stops_auto_adjusted min_dist_pts=" + (string)min_pts);
   return(true);
  }

#endif // VPTC_RISK_MQH
