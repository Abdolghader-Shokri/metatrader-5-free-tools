//+------------------------------------------------------------------+
//| GapMarker.mq5                                                    |
//| Marks the gaps that appear after the market was closed (weekend, |
//| holiday, daily break) and shows whether each one was filled.     |
//| Educational sample.                                              |
//+------------------------------------------------------------------+
#property copyright "expert-mql-metatrader.ir"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

input int   InpMinPoints   = 50;             // Smallest gap to mark, in points
input int   InpMinBreak    = 120;            // Shortest market break, in minutes (0 = every bar)
input int   InpLookback    = 3000;           // Bars to look back
input bool  InpShowFilled  = true;           // Keep the filled gaps on the chart
input color InpOpenColor   = clrOrangeRed;   // Gap that is still open
input color InpFilledColor = clrSilver;      // Gap that was filled
input bool  InpAlerts      = true;           // Alert on a new gap and on a fill

#define PFX "GAPM_"

datetime g_lastBar    = 0;      // the bar the chart was last scanned on
datetime g_newestGap  = 0;      // newest gap already announced
datetime g_oldestOpen = 0;      // oldest gap that is still open; it is followed even when it is older than InpLookback
bool     g_scanned    = false;  // false until the first scan is over (no alerts before that)

int OnInit()
  {
   ObjectsDeleteAll(0, PFX);                    // left by the copy that ran on the last timeframe
   IndicatorSetString(INDICATOR_SHORTNAME, "Gap Marker");
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(reason != REASON_CHARTCHANGE)             // on a new timeframe the new copy may already have drawn
      ObjectsDeleteAll(0, PFX);
  }

// A gap needs two things: a price step and, unless it is switched off, a real break in time.
bool IsGap(const datetime prevTime, const datetime barTime,
           const double prevClose, const double barOpen, const double point)
  {
   long idle = (long)(barTime - prevTime) - PeriodSeconds(_Period);
   if(InpMinBreak > 0 && idle < (long)InpMinBreak * 60)
      return(false);
   return(MathAbs(barOpen - prevClose) >= InpMinPoints * point - point / 10.0);
  }

// First bar, from the gap bar on, whose range reaches the last price before the break; -1 = none.
int FillBar(const int from, const int total, const bool up, const double prevClose,
            const double &high[], const double &low[])
  {
   for(int j = from; j < total; j++)
      if(up ? low[j] <= prevClose : high[j] >= prevClose)
         return(j);
   return(-1);
  }

void DrawGap(const string name, const datetime from, const datetime to, const double a, const double b,
             const bool filled, const int points)
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, from, a, to, b);
   ObjectSetInteger(0, name, OBJPROP_TIME, 1, to);
   ObjectSetInteger(0, name, OBJPROP_COLOR, filled ? InpFilledColor : InpOpenColor);
   ObjectSetInteger(0, name, OBJPROP_FILL, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetString(0, name, OBJPROP_TOOLTIP,
                   StringFormat("Gap %d points, %s", points, filled ? "filled" : "open"));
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
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);
   if(rates_total < 2)
      return(0);

   // A full scan once per bar is enough: a fill is seen at the latest when the bar closes.
   if(prev_calculated > 0 && time[rates_total - 1] == g_lastBar)
      return(rates_total);
   g_lastBar = time[rates_total - 1];

   int      justFilled = 0;
   datetime newest     = g_newestGap;
   int      begin      = rates_total - InpLookback;
   if(g_oldestOpen > 0)
      begin = MathMin(begin, ArrayBsearch(time, g_oldestOpen));
   g_oldestOpen = 0;
   for(int i = MathMax(1, begin); i < rates_total; i++)
     {
      if(!IsGap(time[i - 1], time[i], close[i - 1], open[i], _Point))
         continue;
      bool up     = open[i] > close[i - 1];
      int  filled = FillBar(i, rates_total, up, close[i - 1], high, low);
      int  points = (int)MathRound(MathAbs(open[i] - close[i - 1]) / _Point);
      newest = MathMax(newest, time[i]);
      string id = IntegerToString((long)time[i]);
      if(filled < 0)
        {
         if(g_oldestOpen == 0)
            g_oldestOpen = time[i];
         DrawGap(PFX + "open_" + id, time[i], time[rates_total - 1] + 10 * PeriodSeconds(_Period),
                 close[i - 1], open[i], false, points);
         continue;
        }
      if(ObjectFind(0, PFX + "open_" + id) >= 0)       // it was open at the last scan
        {
         ObjectDelete(0, PFX + "open_" + id);
         justFilled++;
        }
      // The rectangle ends with the bar that filled the gap, so a gap filled in its first bar is still one bar wide.
      if(InpShowFilled && ObjectFind(0, PFX + "done_" + id) < 0)
         DrawGap(PFX + "done_" + id, time[i], time[filled] + PeriodSeconds(_Period), close[i - 1], open[i], true, points);
     }

   if(InpAlerts && g_scanned && newest > g_newestGap)
      Alert(_Symbol, ": new gap after the market break");
   if(InpAlerts && g_scanned && justFilled > 0)
      Alert(_Symbol, ": gaps filled: ", justFilled);
   g_newestGap = newest;
   g_scanned   = true;
   ChartRedraw(0);
   return(rates_total);
  }
//+------------------------------------------------------------------+
