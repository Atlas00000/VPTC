//+------------------------------------------------------------------+
//| Execution.mqh — market send with retries                        |
//+------------------------------------------------------------------+
#ifndef VPTC_EXECUTION_MQH
#define VPTC_EXECUTION_MQH

#include <Trade\Trade.mqh>
#include "Types.mqh"
#include "Logger.mqh"

ENUM_ORDER_TYPE_FILLING VPT_DetectFilling(const string sym)
  {
   const int fm = (int)SymbolInfoInteger(sym, SYMBOL_FILLING_MODE);
   if((fm & SYMBOL_FILLING_FOK) == SYMBOL_FILLING_FOK)
      return(ORDER_FILLING_FOK);
   if((fm & SYMBOL_FILLING_IOC) == SYMBOL_FILLING_IOC)
      return(ORDER_FILLING_IOC);
   return(ORDER_FILLING_RETURN);
  }

bool VPT_RetryableRetcode(const uint rc)
  {
   return(rc == TRADE_RETCODE_REQUOTE ||
          rc == TRADE_RETCODE_PRICE_OFF ||
          rc == TRADE_RETCODE_CONNECTION ||
          rc == TRADE_RETCODE_TIMEOUT ||
          rc == TRADE_RETCODE_TOO_MANY_REQUESTS);
  }

bool VPT_ExecuteMarket(const ENUM_VPT_SIGNAL sig,const string sym,const double lots,
                      const double sl,const double tp,const long magic,
                      const int slippage_points,const int max_retries,const int sleep_ms,
                      const ENUM_VPT_LOG_LEVEL loglvl,string &reason)
  {
   reason = "";
   if(sig != VPT_SIG_BUY && sig != VPT_SIG_SELL)
     {
      reason = "bad_signal";
      return(false);
     }

   CTrade trade;
   trade.SetExpertMagicNumber((int)magic);
   trade.SetDeviationInPoints(slippage_points);
   trade.SetTypeFilling(VPT_DetectFilling(sym));
   trade.SetAsyncMode(false);

   const int tries = (max_retries < 1 ? 1 : (max_retries > 5 ? 5 : max_retries));
   for(int a = 0; a < tries; a++)
     {
      bool ok = false;
      if(sig == VPT_SIG_BUY)
         ok = trade.Buy(lots, sym, 0.0, sl, tp, "VPTC");
      else
         ok = trade.Sell(lots, sym, 0.0, sl, tp, "VPTC");

      if(ok)
        {
         VPT_Log(VPT_LOG_INFO, loglvl,
                 StringFormat("order_ok ticket=%s sym=%s lots=%.4f",
                              (string)trade.ResultOrder(), sym, lots));
         return(true);
        }

      const uint rc = trade.ResultRetcode();
      reason = StringFormat("retcode=%u %s", rc, trade.ResultRetcodeDescription());
      VPT_Log(VPT_LOG_ERROR, loglvl, StringFormat("order_fail sym=%s %s", sym, reason));

      if(!VPT_RetryableRetcode(rc))
         return(false);
      if(a + 1 < tries)
         Sleep(sleep_ms);
     }
   return(false);
  }

#endif // VPTC_EXECUTION_MQH
