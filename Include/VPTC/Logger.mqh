//+------------------------------------------------------------------+
//| Logger.mqh                                                       |
//+------------------------------------------------------------------+
#ifndef VPTC_LOGGER_MQH
#define VPTC_LOGGER_MQH

#include "Types.mqh"

void VPT_Log(const ENUM_VPT_LOG_LEVEL level,const ENUM_VPT_LOG_LEVEL cfg,const string msg)
  {
   if(cfg == VPT_LOG_OFF && level != VPT_LOG_ERROR)
      return;
   if(level == VPT_LOG_ERROR)
     {
      if((int)cfg >= (int)VPT_LOG_ERROR)
         Print("[VPTC][ERR] ", msg);
      return;
     }
   if(level == VPT_LOG_INFO && (int)cfg >= (int)VPT_LOG_INFO)
     {
      Print("[VPTC][INF] ", msg);
      return;
     }
   if(level == VPT_LOG_DEBUG && (int)cfg >= (int)VPT_LOG_DEBUG)
     {
      Print("[VPTC][DBG] ", msg);
      return;
     }
  }

#endif // VPTC_LOGGER_MQH
