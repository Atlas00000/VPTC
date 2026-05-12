//+------------------------------------------------------------------+
//| Indicators.mqh — LTF + HTF handles, closed-bar snapshot           |
//+------------------------------------------------------------------+
#ifndef VPTC_INDICATORS_MQH
#define VPTC_INDICATORS_MQH

#include "Types.mqh"

struct SVPTIndHandles
  {
   int               ema20_ltf;
   int               ema50_ltf;
   int               rsi_ltf;
   int               macd_ltf;
   int               atr_ltf;
   int               ema20_htf;
   int               ema50_htf;
   int               rsi_htf;
  };

void VPT_IndHandlesClear(SVPTIndHandles &h)
  {
   h.ema20_ltf = INVALID_HANDLE;
   h.ema50_ltf = INVALID_HANDLE;
   h.rsi_ltf   = INVALID_HANDLE;
   h.macd_ltf  = INVALID_HANDLE;
   h.atr_ltf   = INVALID_HANDLE;
   h.ema20_htf = INVALID_HANDLE;
   h.ema50_htf = INVALID_HANDLE;
   h.rsi_htf   = INVALID_HANDLE;
  }

void VPT_IndRelease(SVPTIndHandles &h)
  {
   if(h.ema20_ltf != INVALID_HANDLE) { IndicatorRelease(h.ema20_ltf); h.ema20_ltf = INVALID_HANDLE; }
   if(h.ema50_ltf != INVALID_HANDLE) { IndicatorRelease(h.ema50_ltf); h.ema50_ltf = INVALID_HANDLE; }
   if(h.rsi_ltf   != INVALID_HANDLE) { IndicatorRelease(h.rsi_ltf);   h.rsi_ltf   = INVALID_HANDLE; }
   if(h.macd_ltf  != INVALID_HANDLE) { IndicatorRelease(h.macd_ltf);  h.macd_ltf  = INVALID_HANDLE; }
   if(h.atr_ltf   != INVALID_HANDLE) { IndicatorRelease(h.atr_ltf);   h.atr_ltf   = INVALID_HANDLE; }
   if(h.ema20_htf != INVALID_HANDLE) { IndicatorRelease(h.ema20_htf); h.ema20_htf = INVALID_HANDLE; }
   if(h.ema50_htf != INVALID_HANDLE) { IndicatorRelease(h.ema50_htf); h.ema50_htf = INVALID_HANDLE; }
   if(h.rsi_htf   != INVALID_HANDLE) { IndicatorRelease(h.rsi_htf);   h.rsi_htf   = INVALID_HANDLE; }
  }

bool VPT_IndCreate(SVPTIndHandles &h,const string sym,const ENUM_TIMEFRAMES tf,
                   const ENUM_TIMEFRAMES htf_tf,const int rsi_period,
                   const int macd_fast,const int macd_slow,const int macd_sig,
                   const int atr_period,const bool create_htf_rsi)
  {
   VPT_IndHandlesClear(h);
   h.ema20_ltf = iMA(sym, tf, 20, 0, MODE_EMA, PRICE_CLOSE);
   h.ema50_ltf = iMA(sym, tf, 50, 0, MODE_EMA, PRICE_CLOSE);
   h.rsi_ltf   = iRSI(sym, tf, rsi_period, PRICE_CLOSE);
   h.macd_ltf  = iMACD(sym, tf, macd_fast, macd_slow, macd_sig, PRICE_CLOSE);
   h.atr_ltf   = iATR(sym, tf, atr_period);
   h.ema20_htf = iMA(sym, htf_tf, 20, 0, MODE_EMA, PRICE_CLOSE);
   h.ema50_htf = iMA(sym, htf_tf, 50, 0, MODE_EMA, PRICE_CLOSE);
   if(create_htf_rsi)
      h.rsi_htf = iRSI(sym, htf_tf, rsi_period, PRICE_CLOSE);

   if(h.ema20_ltf == INVALID_HANDLE || h.ema50_ltf == INVALID_HANDLE ||
      h.rsi_ltf == INVALID_HANDLE || h.macd_ltf == INVALID_HANDLE || h.atr_ltf == INVALID_HANDLE ||
      h.ema20_htf == INVALID_HANDLE || h.ema50_htf == INVALID_HANDLE)
     {
      VPT_IndRelease(h);
      return(false);
     }
   if(create_htf_rsi && h.rsi_htf == INVALID_HANDLE)
     {
      VPT_IndRelease(h);
      return(false);
     }
   return(true);
  }

bool VPT_CopyBuf1(const int handle,const int buf,const int shift,double &out)
  {
   double b[];
   ArraySetAsSeries(b, true);
   if(CopyBuffer(handle, buf, shift, 1, b) != 1)
      return(false);
   out = b[0];
   return(true);
  }

bool VPT_IndFillSnapshot(SVPTIndHandles &h,const string sym,const ENUM_TIMEFRAMES ltf_tf,
                       const ENUM_TIMEFRAMES htf_tf,const datetime bar1_open_time,
                       const bool htf_use_rsi,SVPTIndSnapshot &s,int &fail_tag)
  {
   ZeroMemory(s);
   s.ind_ok = false;
   s.htf_ok = false;
   fail_tag = 0;

   if(!VPT_CopyBuf1(h.ema20_ltf, 0, 1, s.ema20_1))
     {
      fail_tag = 1;
      return(false);
     }
   if(!VPT_CopyBuf1(h.ema50_ltf, 0, 1, s.ema50_1))
     {
      fail_tag = 2;
      return(false);
     }
   if(!VPT_CopyBuf1(h.ema20_ltf, 0, 2, s.ema20_2))
     {
      fail_tag = 3;
      return(false);
     }
   if(!VPT_CopyBuf1(h.ema50_ltf, 0, 2, s.ema50_2))
     {
      fail_tag = 4;
      return(false);
     }
   if(!VPT_CopyBuf1(h.rsi_ltf,   0, 1, s.rsi_1))
     {
      fail_tag = 5;
      return(false);
     }
   if(!VPT_CopyBuf1(h.macd_ltf,  0, 1, s.macd_main_1))
     {
      fail_tag = 6;
      return(false);
     }
   if(!VPT_CopyBuf1(h.macd_ltf,  1, 1, s.macd_sig_1))
     {
      fail_tag = 7;
      return(false);
     }
   if(!VPT_CopyBuf1(h.atr_ltf,   0, 1, s.atr_1))
     {
      fail_tag = 8;
      return(false);
     }

   s.macd_hist_1 = s.macd_main_1 - s.macd_sig_1;

   const int ltf_sec = (int)PeriodSeconds(ltf_tf);
   const datetime t_probe = bar1_open_time + (ltf_sec > 0 ? ltf_sec : 60) - 1;

   int sh = iBarShift(sym, htf_tf, t_probe, false);
   if(sh < 0)
      sh = iBarShift(sym, htf_tf, bar1_open_time, false);
   if(sh < 0)
     {
      fail_tag = 10;
      return(false);
     }

   const int need_bc = sh + 55;
   if(BarsCalculated(h.ema20_htf) < need_bc || BarsCalculated(h.ema50_htf) < need_bc)
     {
      fail_tag = 11;
      return(false);
     }
   if(htf_use_rsi && h.rsi_htf != INVALID_HANDLE && BarsCalculated(h.rsi_htf) < sh + 5)
     {
      fail_tag = 12;
      return(false);
     }

   if(!VPT_CopyBuf1(h.ema20_htf, 0, sh, s.ema20_htf))
     {
      fail_tag = 20;
      return(false);
     }
   if(!VPT_CopyBuf1(h.ema50_htf, 0, sh, s.ema50_htf))
     {
      fail_tag = 21;
      return(false);
     }

   MqlRates h1[];
   ArraySetAsSeries(h1, true);
   if(CopyRates(sym, htf_tf, sh, 1, h1) != 1)
     {
      fail_tag = 22;
      return(false);
     }
   s.close_htf = h1[0].close;

   s.rsi_htf = 50.0;
   if(htf_use_rsi && h.rsi_htf != INVALID_HANDLE)
     {
      if(!VPT_CopyBuf1(h.rsi_htf, 0, sh, s.rsi_htf))
        {
         fail_tag = 23;
         return(false);
        }
     }

   s.ind_ok = true;
   s.htf_ok = true;
   return(true);
  }

bool VPT_FillBarSnap(const string sym,const ENUM_TIMEFRAMES tf,SVPTBarSnap &b)
  {
   ZeroMemory(b);
   b.rates_ok = false;
   MqlRates ra[];
   ArraySetAsSeries(ra, true);
   const int need = 130;
   if(CopyRates(sym, tf, 0, need, ra) < need)
      return(false);

   b.c1 = ra[1].close;
   b.c2 = ra[2].close;
   b.h1 = ra[1].high;
   b.l1 = ra[1].low;
   b.h2 = ra[2].high;
   b.l2 = ra[2].low;
   b.vol1 = VPT_EffectiveVolumeLongs(ra[1].tick_volume, ra[1].real_volume);
   b.vol2 = VPT_EffectiveVolumeLongs(ra[2].tick_volume, ra[2].real_volume);

   double sum = 0.0;
   int cnt = 0;
   for(int i = 2; i <= 21; i++)
     {
      sum += VPT_EffectiveVolumeLongs(ra[i].tick_volume, ra[i].real_volume);
      cnt++;
     }
   if(cnt == 0)
      return(false);
   b.vol_avg20_at2 = sum / (double)cnt;

   b.rates_ok = true;
   return(true);
  }

#endif // VPTC_INDICATORS_MQH
