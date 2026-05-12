//+------------------------------------------------------------------+
//| Types.mqh — VPTC Phase 1                                        |
//+------------------------------------------------------------------+
#ifndef VPTC_TYPES_MQH
#define VPTC_TYPES_MQH

enum ENUM_VPT_LOG_LEVEL
  {
   VPT_LOG_OFF   = 0,
   VPT_LOG_ERROR = 1,
   VPT_LOG_INFO  = 2,
   VPT_LOG_DEBUG = 3
  };

enum ENUM_VPT_TRADE_PERM
  {
   VPT_PERM_BUY  = 0,
   VPT_PERM_SELL = 1,
   VPT_PERM_BOTH = 2
  };

enum ENUM_VPT_SL_MODE
  {
   VPT_SL_FIXED     = 0,
   VPT_SL_ATR       = 1,
   VPT_SL_STRUCTURE = 2
  };

enum ENUM_VPT_SIGNAL
  {
   VPT_SIG_NONE = 0,
   VPT_SIG_BUY  = 1,
   VPT_SIG_SELL = 2
  };

struct SVPTVpLevels
  {
   double            poc;
   double            vah;
   double            val;
   bool              valid;
  };

struct SVPTIndSnapshot
  {
   double            ema20_1;
   double            ema50_1;
   double            ema20_2;
   double            ema50_2;
   double            rsi_1;
   double            macd_main_1;
   double            macd_sig_1;
   double            macd_hist_1;
   double            atr_1;
   double            ema20_htf;
   double            ema50_htf;
   double            close_htf;
   double            rsi_htf;
   bool              htf_ok;
   bool              ind_ok;
  };

struct SVPTBarSnap
  {
   double            c1, c2, h1, l1, h2, l2;
   double            vol1, vol2;
   double            vol_avg20_at2; // mean effective volume bars [2..21]
   bool              rates_ok;
  };

double VPT_EffectiveVolumeLongs(const long tick_vol,const long real_vol)
  {
   double v = (double)tick_vol;
   if(v <= 0.0)
      v = (double)real_vol;
   if(v <= 0.0)
      v = 1.0;
   return(v);
  }

#endif // VPTC_TYPES_MQH
