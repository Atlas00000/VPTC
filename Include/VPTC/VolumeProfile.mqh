//+------------------------------------------------------------------+
//| VolumeProfile.mqh — rolling tick-volume profile (Phase 1)         |
//+------------------------------------------------------------------+
#ifndef VPTC_VOLUMEPROFILE_MQH
#define VPTC_VOLUMEPROFILE_MQH

#include "Types.mqh"

#define VPT_VP_MAX_BINS 128

ENUM_TIMEFRAMES VPT_MapHtfDefault(const ENUM_TIMEFRAMES ctf)
  {
   switch(ctf)
     {
      case PERIOD_M1:  return PERIOD_M5;
      case PERIOD_M5:  return PERIOD_M15;
      case PERIOD_M15: return PERIOD_H1;
      case PERIOD_M30: return PERIOD_H4;
      case PERIOD_H1:  return PERIOD_H4;
      case PERIOD_H4:  return PERIOD_D1;
      case PERIOD_D1:  return PERIOD_W1;
      case PERIOD_W1:  return PERIOD_MN1;
      case PERIOD_MN1: return PERIOD_MN1;
      default:         return PERIOD_H4;
     }
  }

ENUM_TIMEFRAMES VPT_ResolveHtf(const ENUM_TIMEFRAMES chart_tf,const bool use_auto,
                               const ENUM_TIMEFRAMES manual_tf)
  {
   if(use_auto)
      return VPT_MapHtfDefault(chart_tf);
   return manual_tf;
  }

bool VPT_ComputeVpFromRates(MqlRates &ra[],const int start_shift,const int lookback,
                            const double value_area_pct,SVPTVpLevels &out)
  {
   ZeroMemory(out);
   out.valid = false;
   if(lookback < 10 || start_shift < 0)
      return(false);

   double lo = DBL_MAX;
   double hi = -DBL_MAX;
   for(int k = 0; k < lookback; k++)
     {
      int i = start_shift + k;
      if(i >= ArraySize(ra))
         return(false);
      if(ra[i].low < lo)  lo = ra[i].low;
      if(ra[i].high > hi) hi = ra[i].high;
     }

   if(hi <= lo)
      return(false);

   const int NB = VPT_VP_MAX_BINS;
   double step = (hi - lo) / (double)NB;
   if(step <= 0.0)
      return(false);

   double volbin[];
   ArrayResize(volbin, NB);
   ArrayInitialize(volbin, 0.0);

   double total_vol = 0.0;
   for(int k = 0; k < lookback; k++)
     {
      int i = start_shift + k;
      const double typ = (ra[i].high + ra[i].low + ra[i].close) / 3.0;
      int b = (int)MathFloor((typ - lo) / step);
      if(b < 0) b = 0;
      if(b >= NB) b = NB - 1;
      const double v = VPT_EffectiveVolumeLongs(ra[i].tick_volume, ra[i].real_volume);
      volbin[b] += v;
      total_vol += v;
     }

   if(total_vol <= 0.0)
      return(false);

   int poc_bin = 0;
   double vmax = -1.0;
   for(int b = 0; b < NB; b++)
     {
      if(volbin[b] > vmax)
        {
         vmax = volbin[b];
         poc_bin = b;
        }
     }

   const double target = total_vol * (value_area_pct / 100.0);
   double acc = volbin[poc_bin];
   int lo_bin = poc_bin;
   int hi_bin = poc_bin;

   while(acc + 1e-12 < target && (lo_bin > 0 || hi_bin < NB - 1))
     {
      double left_extra = (lo_bin > 0) ? volbin[lo_bin - 1] : -1.0;
      double right_extra = (hi_bin < NB - 1) ? volbin[hi_bin + 1] : -1.0;
      if(right_extra >= left_extra)
        {
         if(hi_bin < NB - 1)
           {
            hi_bin++;
            acc += volbin[hi_bin];
           }
         else if(lo_bin > 0)
           {
            lo_bin--;
            acc += volbin[lo_bin];
           }
         else
            break;
        }
      else
        {
         if(lo_bin > 0)
           {
            lo_bin--;
            acc += volbin[lo_bin];
           }
         else if(hi_bin < NB - 1)
           {
            hi_bin++;
            acc += volbin[hi_bin];
           }
         else
            break;
        }
     }

   out.val = lo + lo_bin * step;
   out.vah = lo + (hi_bin + 1) * step;
   out.poc = lo + (poc_bin + 0.5) * step;

   if(out.val >= out.vah)
      return(false);

   out.valid = true;
   return(true);
  }

#endif // VPTC_VOLUMEPROFILE_MQH
