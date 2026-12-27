//+------------------------------------------------------------------+
//|                                            ConfirmedFractals.mq5 |
//|                                   Expert MQL - free MT5 tools    |
//|                                https://expert-mql-metatrader.ir/ |
//+------------------------------------------------------------------+
// Bill Williams fractals that use closed bars only.
// A fractal is drawn when the last bar on its right has closed, and it
// is never moved or removed afterwards. Two dotted lines show the last
// confirmed fractal high and low, starting on the bar after the
// confirmation, so the chart shows what a trader could know at the time.
// Alerts (optional): a new confirmed fractal, and a bar that closed
// beyond the last fractal level.
#property copyright "Expert MQL"
#property link      "https://expert-mql-metatrader.ir/"
#property version   "1.00"
#property description "Fractals from closed bars only: no redraw, levels and alerts."
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   4
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrTomato
#property indicator_label1  "Fractal high"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrDeepSkyBlue
#property indicator_label2  "Fractal low"
#property indicator_type3   DRAW_ARROW
#property indicator_color3  clrTomato
#property indicator_label3  "Last fractal high"
#property indicator_type4   DRAW_ARROW
#property indicator_color4  clrDeepSkyBlue
#property indicator_label4  "Last fractal low"

enum ENUM_FRACTAL_ALERT
  {
   ALERT_OFF   = 0, // No alerts
   ALERT_NEW   = 1, // New confirmed fractal
   ALERT_BREAK = 2, // Bar closed beyond the last fractal level
   ALERT_BOTH  = 3  // Both
  };

input int                InpLeft       = 2;         // Bars on the left (Bill Williams: 2)
input int                InpRight      = 2;         // Bars on the right = bars of delay (Bill Williams: 2)
input bool               InpShowLevels = true;      // Show the last fractal high and low
input ENUM_FRACTAL_ALERT InpAlerts     = ALERT_OFF; // Alerts
input bool               InpPush       = false;     // Also send a push notification

double g_up[];      // fractal high, on the fractal bar
double g_down[];    // fractal low, on the fractal bar
double g_upLvl[];   // last confirmed fractal high known on this bar
double g_downLvl[]; // last confirmed fractal low known on this bar

datetime g_lastAlertBar = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpLeft < 1 || InpLeft > 20 || InpRight < 1 || InpRight > 20)
     {
      Print("ConfirmedFractals: bars on each side must be between 1 and 20");
      return(INIT_PARAMETERS_INCORRECT);
     }
   SetIndexBuffer(0, g_up, INDICATOR_DATA);
   SetIndexBuffer(1, g_down, INDICATOR_DATA);
   SetIndexBuffer(2, g_upLvl, INDICATOR_DATA);
   SetIndexBuffer(3, g_downLvl, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_ARROW, 217);
   PlotIndexSetInteger(1, PLOT_ARROW, 218);
   PlotIndexSetInteger(0, PLOT_ARROW_SHIFT, -10);
   PlotIndexSetInteger(1, PLOT_ARROW_SHIFT, 10);
   PlotIndexSetInteger(2, PLOT_ARROW, 159);
   PlotIndexSetInteger(3, PLOT_ARROW, 159);
   for(int p = 0; p < 4; p++)
     {
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);
      PlotIndexSetInteger(p, PLOT_DRAW_BEGIN, InpLeft + InpRight + 1);
     }
   if(!InpShowLevels)
     {
      PlotIndexSetInteger(2, PLOT_DRAW_TYPE, DRAW_NONE);
      PlotIndexSetInteger(3, PLOT_DRAW_TYPE, DRAW_NONE);
     }
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   IndicatorSetString(INDICATOR_SHORTNAME,
                      StringFormat("ConfirmedFractals(%d,%d)", InpLeft, InpRight));
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Same rule as the MetaTrader 5 Fractals indicator: higher than    |
//| the bars on the right, not lower than the bars on the left.      |
//+------------------------------------------------------------------+
bool IsUp(const double &high[], const int c)
  {
   for(int k = 1; k <= InpRight; k++)
      if(!(high[c] > high[c + k]))
         return(false);
   for(int k = 1; k <= InpLeft; k++)
      if(!(high[c] >= high[c - k]))
         return(false);
   return(true);
  }

bool IsDown(const double &low[], const int c)
  {
   for(int k = 1; k <= InpRight; k++)
      if(!(low[c] < low[c + k]))
         return(false);
   for(int k = 1; k <= InpLeft; k++)
      if(!(low[c] <= low[c - k]))
         return(false);
   return(true);
  }

//+------------------------------------------------------------------+
void Notify(const string text)
  {
   Alert(text);
   if(InpPush)
      SendNotification(text);
  }

//+------------------------------------------------------------------+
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
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);
   int first = InpLeft + InpRight + 1;
   if(rates_total <= first + 1)
      return(0);

   int start;
   if(prev_calculated <= 0 || prev_calculated > rates_total)
     {
      for(int i = 0; i < first; i++)
        {
         g_up[i] = EMPTY_VALUE;
         g_down[i] = EMPTY_VALUE;
         g_upLvl[i] = EMPTY_VALUE;
         g_downLvl[i] = EMPTY_VALUE;
        }
      start = first;
      g_lastAlertBar = time[rates_total - 1]; // no alert for bars closed before the load
     }
   else
      start = prev_calculated - 1; // the bar that was still open last time

   // Bar j is the newest bar of this step. Bar c = j - 1 - InpRight can be
   // judged, because its last bar on the right (j - 1) has closed.
   for(int j = start; j < rates_total && !IsStopped(); j++)
     {
      g_up[j] = EMPTY_VALUE;     // too new to be a fractal
      g_down[j] = EMPTY_VALUE;
      int c = j - 1 - InpRight;
      bool up = false, down = false;
      if(c >= InpLeft)
        {
         up = IsUp(high, c);
         down = IsDown(low, c);
         g_up[c] = up ? high[c] : EMPTY_VALUE;
         g_down[c] = down ? low[c] : EMPTY_VALUE;
        }
      g_upLvl[j] = up ? high[c] : g_upLvl[j - 1];
      g_downLvl[j] = down ? low[c] : g_downLvl[j - 1];
     }

   // Alerts: once per bar, for the bar that has just closed, never while
   // the history is loading.
   int k = rates_total - 2; // the bar that has just closed
   if(InpAlerts != ALERT_OFF && prev_calculated > 0 && k > first
      && time[rates_total - 1] != g_lastAlertBar)
     {
      g_lastAlertBar = time[rates_total - 1];
      string tf = StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7);
      if(InpAlerts == ALERT_NEW || InpAlerts == ALERT_BOTH)
        {
         int c = k - InpRight;
         if(g_up[c] != EMPTY_VALUE)
            Notify(StringFormat("%s %s: fractal high %s confirmed (bar %s)", _Symbol, tf,
                                DoubleToString(g_up[c], _Digits), TimeToString(time[c])));
         if(g_down[c] != EMPTY_VALUE)
            Notify(StringFormat("%s %s: fractal low %s confirmed (bar %s)", _Symbol, tf,
                                DoubleToString(g_down[c], _Digits), TimeToString(time[c])));
        }
      if(InpAlerts == ALERT_BREAK || InpAlerts == ALERT_BOTH)
        {
         if(g_upLvl[k] != EMPTY_VALUE && close[k] > g_upLvl[k]
            && !(close[k - 1] > g_upLvl[k])) // first close beyond the line shown on bar k
            Notify(StringFormat("%s %s: bar closed at %s, above the last fractal high %s", _Symbol, tf,
                                DoubleToString(close[k], _Digits), DoubleToString(g_upLvl[k], _Digits)));
         if(g_downLvl[k] != EMPTY_VALUE && close[k] < g_downLvl[k]
            && !(close[k - 1] < g_downLvl[k]))
            Notify(StringFormat("%s %s: bar closed at %s, below the last fractal low %s", _Symbol, tf,
                                DoubleToString(close[k], _Digits), DoubleToString(g_downLvl[k], _Digits)));
        }
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
