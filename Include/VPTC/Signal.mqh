//+------------------------------------------------------------------+
//| Signal.mqh — closed-bar logic per concept.md                      |
//+------------------------------------------------------------------+
#ifndef VPTC_SIGNAL_MQH
#define VPTC_SIGNAL_MQH

#include "Types.mqh"

bool VPT_HtfBiasLong(const SVPTIndSnapshot &s,const bool use_rsi,const double htf_rsi_min)
  {
   if(!s.ind_ok || !s.htf_ok)
      return(false);
   if(s.ema20_htf <= s.ema50_htf)
      return(false);
   if(s.close_htf <= s.ema20_htf)
      return(false);
   if(use_rsi && s.rsi_htf <= htf_rsi_min)
      return(false);
   return(true);
  }

bool VPT_HtfBiasShort(const SVPTIndSnapshot &s,const bool use_rsi,const double htf_rsi_max)
  {
   if(!s.ind_ok || !s.htf_ok)
      return(false);
   if(s.ema20_htf >= s.ema50_htf)
      return(false);
   if(s.close_htf >= s.ema20_htf)
      return(false);
   if(use_rsi && s.rsi_htf >= htf_rsi_max)
      return(false);
   return(true);
  }

bool VPT_CoreLong(const SVPTIndSnapshot &s,const SVPTBarSnap &b,const SVPTVpLevels &vp,
                  const double tol_price,const double vol_mult,const double min_slope_points,
                  const double point,const double rsi_long_min,const double macd_hist_long_min)
  {
   if(!vp.valid || !b.rates_ok || !s.ind_ok)
      return(false);

   if(!(b.c1 > s.ema20_1 && s.ema20_1 > s.ema50_1))
      return(false);
   if(!(s.ema20_1 > s.ema20_2))
      return(false);
   if(min_slope_points > 0.0)
     {
      const double slope = (s.ema20_1 - s.ema20_2) / point;
      if(slope < min_slope_points)
         return(false);
     }
   if(s.rsi_1 < rsi_long_min)
      return(false);
   if(s.macd_hist_1 <= macd_hist_long_min)
      return(false);

   if(!(b.c1 > vp.vah && b.c2 > vp.vah))
      return(false);

   const double vthr = b.vol_avg20_at2 * vol_mult;
   if(!(b.c2 > vp.vah && b.vol2 > vthr))
      return(false);

   if(!(b.l1 >= vp.vah - tol_price && b.l1 <= vp.vah + tol_price && b.c1 > vp.vah))
      return(false);

   return(true);
  }

bool VPT_CoreShort(const SVPTIndSnapshot &s,const SVPTBarSnap &b,const SVPTVpLevels &vp,
                   const double tol_price,const double vol_mult,const double min_slope_points,
                   const double point,const double rsi_short_max,const double macd_hist_short_max)
  {
   if(!vp.valid || !b.rates_ok || !s.ind_ok)
      return(false);

   if(!(b.c1 < s.ema20_1 && s.ema20_1 < s.ema50_1))
      return(false);
   if(!(s.ema20_1 < s.ema20_2))
      return(false);
   if(min_slope_points > 0.0)
     {
      const double slope = (s.ema20_2 - s.ema20_1) / point;
      if(slope < min_slope_points)
         return(false);
     }
   if(s.rsi_1 > rsi_short_max)
      return(false);
   if(s.macd_hist_1 >= macd_hist_short_max)
      return(false);

   if(!(b.c1 < vp.val && b.c2 < vp.val))
      return(false);

   const double vthr = b.vol_avg20_at2 * vol_mult;
   if(!(b.c2 < vp.val && b.vol2 > vthr))
      return(false);

   if(!(b.h1 >= vp.val - tol_price && b.h1 <= vp.val + tol_price && b.c1 < vp.val))
      return(false);

   return(true);
  }

ENUM_VPT_SIGNAL VPT_EvaluateSignal(const SVPTIndSnapshot &s,const SVPTBarSnap &b,
                                   const SVPTVpLevels &vp,const bool htf_use_rsi,
                                   const double htf_rsi_long_min,const double htf_rsi_short_max,
                                   const double tol_price,const double vol_mult,
                                   const double min_slope_points,const double point,
                                   const double rsi_long_min,const double rsi_short_max,
                                   const double macd_hist_long_min,const double macd_hist_short_max)
  {
   const bool ok_long  = VPT_HtfBiasLong(s, htf_use_rsi, htf_rsi_long_min) &&
                         VPT_CoreLong(s, b, vp, tol_price, vol_mult, min_slope_points, point,
                                      rsi_long_min, macd_hist_long_min);
   const bool ok_short = VPT_HtfBiasShort(s, htf_use_rsi, htf_rsi_short_max) &&
                         VPT_CoreShort(s, b, vp, tol_price, vol_mult, min_slope_points, point,
                                       rsi_short_max, macd_hist_short_max);

   if(ok_long && ok_short)
      return(VPT_SIG_NONE);
   if(ok_long)
      return(VPT_SIG_BUY);
   if(ok_short)
      return(VPT_SIG_SELL);
   return(VPT_SIG_NONE);
  }

#endif // VPTC_SIGNAL_MQH
