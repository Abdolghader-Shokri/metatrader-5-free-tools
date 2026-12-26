//+------------------------------------------------------------------+
//| SpreadMeter.mq5                                                  |
//| Spread of every bar as a histogram, the live spread as a label   |
//| (points, pips, cost of one lot) and an alert above a limit.      |
//| Educational sample.                                              |
//+------------------------------------------------------------------+
#property copyright "expert-mql-metatrader.ir"
#property version   "1.00"
#property indicator_separate_window
#property indicator_buffers 3
#property indicator_plots   2

#property indicator_label1  "Spread (points)"
#property indicator_type1   DRAW_COLOR_HISTOGRAM
#property indicator_color1  clrSteelBlue,clrTomato
#property indicator_width1  2
#property indicator_label2  "Average"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrGold

input int  InpLimitPoints = 20;     // Limit, in points: above it the bar turns red
input int  InpAverageBars = 50;     // Bars in the average
input bool InpAlert       = true;   // Alert (once per bar) when the live spread is above the limit
input int  InpFontSize    = 11;     // Size of the label

#define LBL "SPRM_label"

double   BufSpread[], BufColor[], BufAverage[];
datetime g_alertBar = 0;            // the bar of the last alert

int OnInit()
  {
   if(InpAverageBars < 1)
      return(INIT_PARAMETERS_INCORRECT);
   ObjectDelete(0, LBL);                        // left by the copy that ran on the last timeframe
   SetIndexBuffer(0, BufSpread, INDICATOR_DATA);
   SetIndexBuffer(1, BufColor, INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2, BufAverage, INDICATOR_DATA);
   PlotIndexSetInteger(1, PLOT_DRAW_BEGIN, InpAverageBars - 1);
   IndicatorSetInteger(INDICATOR_DIGITS, 1);
   IndicatorSetInteger(INDICATOR_LEVELS, 1);
   IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, InpLimitPoints);
   IndicatorSetString(INDICATOR_SHORTNAME, "Spread Meter");
   EventSetTimer(1);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(reason != REASON_CHARTCHANGE)             // on a new timeframe the new copy may already have drawn
      ObjectDelete(0, LBL);
  }

// One pip is ten points on symbols quoted with 3 or 5 digits, otherwise one point.
double PointsPerPip(const int digits)
  {
   return((digits == 3 || digits == 5) ? 10.0 : 1.0);
  }

// What crossing the spread costs for a position of one lot, in the account currency.
double SpreadCost(const double points, const double point, const double tickSize, const double tickValue)
  {
   if(tickSize <= 0.0)
      return(0.0);
   return(points * point / tickSize * tickValue);
  }

void ShowLive()
  {
   MqlTick t;
   if(!SymbolInfoTick(_Symbol, t) || t.ask <= 0.0 || t.bid <= 0.0)
      return;
   double points = MathRound((t.ask - t.bid) / _Point);
   double cost   = SpreadCost(points, _Point,
                              SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE),
                              SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE));
   string text = StringFormat("Spread: %.0f points = %.1f pips   1 lot: %.2f %s",
                              points, points / PointsPerPip(_Digits), cost,
                              AccountInfoString(ACCOUNT_CURRENCY));
   if(ObjectFind(0, LBL) < 0)
     {
      ObjectCreate(0, LBL, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, LBL, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, LBL, OBJPROP_XDISTANCE, 10);
      ObjectSetInteger(0, LBL, OBJPROP_YDISTANCE, 24);
      ObjectSetInteger(0, LBL, OBJPROP_FONTSIZE, InpFontSize);
      ObjectSetInteger(0, LBL, OBJPROP_SELECTABLE, false);
     }
   ObjectSetString(0, LBL, OBJPROP_TEXT, text);
   ObjectSetInteger(0, LBL, OBJPROP_COLOR, points > InpLimitPoints ? clrTomato : clrLimeGreen);

   datetime bar = iTime(_Symbol, _Period, 0);
   if(InpAlert && points > InpLimitPoints && bar != g_alertBar)
     {
      g_alertBar = bar;
      Alert(_Symbol, ": spread is ", DoubleToString(points, 0), " points (limit ", InpLimitPoints, ")");
     }
   ChartRedraw(0);
  }

void OnTimer()
  {
   ShowLive();
  }

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   ArraySetAsSeries(spread, false);
   int start = (prev_calculated > 0) ? prev_calculated - 1 : 0;
   for(int i = start; i < rates_total && !IsStopped(); i++)
     {
      BufSpread[i] = spread[i];
      BufColor[i]  = (spread[i] > InpLimitPoints) ? 1 : 0;
      double sum = 0.0;
      int    n   = MathMin(InpAverageBars, i + 1);
      for(int k = 0; k < n; k++)
         sum += spread[i - k];
      BufAverage[i] = sum / n;
     }
   ShowLive();
   return(rates_total);
  }
//+------------------------------------------------------------------+
