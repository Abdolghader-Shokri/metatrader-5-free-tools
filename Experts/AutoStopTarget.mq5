//+------------------------------------------------------------------+
//| AutoStopTarget.mq5                                               |
//| Gives every position that has no stop loss or no take profit one |
//| of each. It never opens or closes a trade and never changes a    |
//| level that is already set. Trades that are open when it starts   |
//| are filled in too, measured from their entry price: look at them |
//| first. One chart per symbol: on two charts of the same symbol    |
//| both may act on the same trade. Educational sample: demo first.  |
//+------------------------------------------------------------------+
#property copyright "expert-mql-metatrader.ir"
#property version   "1.00"

#include <Trade\Trade.mqh>

enum ENUM_STOP_MODE
  {
   STOP_POINTS,     // Fixed distance in points
   STOP_ATR         // ATR of the last closed bar x multiplier
  };

input ENUM_STOP_MODE  InpMode       = STOP_ATR;    // How the stop distance is found
input int             InpPoints     = 300;         // Distance in points (fixed mode)
input ENUM_TIMEFRAMES InpAtrTF      = PERIOD_H1;   // Timeframe of the ATR
input int             InpAtrPeriod  = 14;          // Period of the ATR
input double          InpAtrMult    = 2.0;         // Multiplier of the ATR
input double          InpReward     = 2.0;         // Take profit = stop distance x this (0 = no take profit)
input bool            InpManualOnly = true;        // Only positions opened by hand (magic number 0)
input int             InpRetrySec   = 10;          // Seconds to wait after a refused request

CTrade   g_trade;
int      g_atr      = INVALID_HANDLE;
datetime g_waitTill = 0;        // no request before this time
ulong    g_warned[];            // positions that were past a level when they were seen
bool     g_noAtr    = false;    // the missing ATR was reported

int OnInit()
  {
   if(InpMode == STOP_ATR ? InpAtrMult <= 0.0 : InpPoints <= 0)
     {
      Print("The stop distance must be greater than zero.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMode == STOP_ATR)
     {
      g_atr = iATR(_Symbol, InpAtrTF, InpAtrPeriod);
      if(g_atr == INVALID_HANDLE)
         return(INIT_FAILED);
     }
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_atr != INVALID_HANDLE)
      IndicatorRelease(g_atr);
  }

// Distance of the stop from the entry price; 0 = not known yet.
double StopDistance()
  {
   if(InpMode == STOP_POINTS)
      return(InpPoints * _Point);
   double a[1];
   if(CopyBuffer(g_atr, 0, 1, 1, a) != 1 || a[0] <= 0.0 || a[0] == EMPTY_VALUE)
      return(0.0);
   return(a[0] * InpAtrMult);
  }

// Round to the price step of the symbol, upwards or downwards.
double ToStep(const double price, const double step, const bool up)
  {
   double n = price / step;
   return((up ? MathCeil(n - 1e-7) : MathFloor(n + 1e-7)) * step);
  }

// Stop loss for a position; 0 = none now: the market is past it or nearer to it than "room", or it is below zero.
double StopFor(const bool buy, const double entry, const double bid, const double ask,
               const double distance, const double minGap, const double room, const double step)
  {
   double sl = buy ? entry - distance : entry + distance;
   if(sl <= 0.0 || (buy ? sl >= bid - room : sl <= ask + room))
      return(0.0);
   // Closer than the broker allows: move the level out, never in.
   sl = buy ? MathMin(sl, bid - minGap) : MathMax(sl, ask + minGap);
   return(ToStep(sl, step, !buy));
  }

// Take profit for a position; 0 = none now, as above.
double TargetFor(const bool buy, const double entry, const double bid, const double ask,
                 const double distance, const double minGap, const double room, const double step)
  {
   double tp = buy ? entry + distance : entry - distance;
   if(buy ? tp <= bid + room : tp >= ask - room)
      return(0.0);
   tp = buy ? MathMax(tp, bid + minGap) : MathMin(tp, ask - minGap);
   return(ToStep(tp, step, buy));
  }

bool Warned(const ulong ticket)
  {
   for(int i = ArraySize(g_warned) - 1; i >= 0; i--)
      if(g_warned[i] == ticket)
         return(true);
   return(false);
  }

void Forget(const ulong ticket)
  {
   int last = ArraySize(g_warned) - 1;
   for(int i = last; i >= 0; i--)
      if(g_warned[i] == ticket)
        {
         g_warned[i] = g_warned[last];
         ArrayResize(g_warned, last);
         return;
        }
  }

void OnTick()
  {
   if(TimeCurrent() < g_waitTill)
      return;
   double distance = StopDistance();
   if(distance <= 0.0)
     {
      if(!g_noAtr)
         Print("The ATR is not ready: no level is set until it is.");
      g_noAtr = true;
      return;
     }
   g_noAtr = false;

   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(step <= 0.0)
      step = _Point;
   // One price step more than the smallest distance the broker allows.
   double minGap = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point + step;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      if(InpManualOnly && PositionGetInteger(POSITION_MAGIC) != 0)
         continue;
      bool   buy   = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double oldSl = PositionGetDouble(POSITION_SL), sl = oldSl;
      double oldTp = PositionGetDouble(POSITION_TP), tp = oldTp;
      if(oldSl != 0.0 && (oldTp != 0.0 || InpReward <= 0.0))
        {
         Forget(ticket);                        // nothing is missing; a level deleted later counts as new
         continue;
        }

      // Once the price was past a level, the level waits until the price is back on the right side of it by
      // half of the stop distance: a stop that is set right beside the market would only close the trade.
      bool   warned = Warned(ticket);

      // Only an empty level is filled in; a level set by the trader stays as it is.
      double risk = distance;
      if(oldSl == 0.0)
         sl = StopFor(buy, entry, bid, ask, distance, minGap, warned ? distance / 2.0 : 0.0, step);
      else
         if(buy ? oldSl < entry : oldSl > entry)
            risk = MathAbs(entry - oldSl);      // the reward is measured from the trader's own stop
      if(oldTp == 0.0 && InpReward > 0.0)
         tp = TargetFor(buy, entry, bid, ask, risk * InpReward, minGap, warned ? risk / 2.0 : 0.0, step);

      if((sl == 0.0 || (tp == 0.0 && InpReward > 0.0)) && !warned)
        {
         int n = ArraySize(g_warned);
         ArrayResize(g_warned, n + 1);
         g_warned[n] = ticket;
         Alert(_Symbol, " #", ticket, ": no ", sl == 0.0 ? "stop loss" : "take profit", " now, its place is already behind the price",
               " (or below zero). It is set only when the price is back by half of the stop distance. Decide by hand.");
        }
      tp = MathMax(tp, 0.0);                    // a target below zero is no target; the stop must not wait for it
      if(sl == oldSl && tp == oldTp)
         continue;
      // "true" only means that the request was sent; the answer of the server is in the return code.
      if(!g_trade.PositionModify(ticket, NormalizeDouble(sl, _Digits), NormalizeDouble(tp, _Digits)) ||
         g_trade.ResultRetcode() != TRADE_RETCODE_DONE)
        {
         Print("Refused #", ticket, ": ", g_trade.ResultRetcodeDescription());
         g_waitTill = TimeCurrent() + InpRetrySec;   // the other positions are still handled in this pass
        }
     }
  }
//+------------------------------------------------------------------+
