//+------------------------------------------------------------------+
//| SessionVWAP.mq5                                                  |
//| Volume weighted average price that starts again every day, week  |
//| or month, with two standard deviation bands. Educational sample. |
//+------------------------------------------------------------------+
#property copyright "expert-mql-metatrader.ir"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 8
#property indicator_plots   5

#property indicator_label1  "VWAP"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrGold
#property indicator_width1  2
#property indicator_label2  "Upper 1"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrSteelBlue
#property indicator_label3  "Lower 1"
#property indicator_type3   DRAW_LINE
#property indicator_color3  clrSteelBlue
#property indicator_label4  "Upper 2"
#property indicator_type4   DRAW_LINE
#property indicator_color4  clrTomato
#property indicator_style4  STYLE_DOT
#property indicator_label5  "Lower 2"
#property indicator_type5   DRAW_LINE
#property indicator_color5  clrTomato
#property indicator_style5  STYLE_DOT

enum ENUM_ANCHOR
  {
   ANCHOR_DAY,      // Day
   ANCHOR_WEEK,     // Week
   ANCHOR_MONTH     // Month
  };

input ENUM_ANCHOR InpAnchor     = ANCHOR_DAY;  // Start again every
input int         InpStartHour  = 0;           // Hour the day starts (server time)
input bool        InpRealVolume = false;       // Use real volume when the broker sends it
input double      InpBand1      = 1.0;         // First band, in standard deviations
input double      InpBand2      = 2.0;         // Second band, in standard deviations

double BufVwap[], BufUp1[], BufDn1[], BufUp2[], BufDn2[];   // drawn
double SumV[], SumPV[], SumPPV[];                           // running sums since the anchor

int OnInit()
  {
   SetIndexBuffer(0, BufVwap, INDICATOR_DATA);
   SetIndexBuffer(1, BufUp1, INDICATOR_DATA);
   SetIndexBuffer(2, BufDn1, INDICATOR_DATA);
   SetIndexBuffer(3, BufUp2, INDICATOR_DATA);
   SetIndexBuffer(4, BufDn2, INDICATOR_DATA);
   SetIndexBuffer(5, SumV, INDICATOR_CALCULATIONS);
   SetIndexBuffer(6, SumPV, INDICATOR_CALCULATIONS);
   SetIndexBuffer(7, SumPPV, INDICATOR_CALCULATIONS);
   for(int p = 0; p < 5; p++)
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits + 1);
   IndicatorSetString(INDICATOR_SHORTNAME, "Session VWAP");
   return(INIT_SUCCEEDED);
  }

// A number that changes exactly when a new day, week or month starts.
long AnchorId(const datetime t)
  {
   datetime s = t - InpStartHour * 3600;
   if(InpAnchor == ANCHOR_DAY)
      return((long)s / 86400);
   if(InpAnchor == ANCHOR_WEEK)
      return(((long)s / 86400 + 4) / 7);   // day 0 was a Thursday, so weeks change on Sunday
   MqlDateTime m;
   TimeToStruct(s, m);
   return((long)m.year * 12 + m.mon);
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
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);
   ArraySetAsSeries(tick_volume, false);
   ArraySetAsSeries(volume, false);

   int start = (prev_calculated > 0) ? prev_calculated - 1 : 0;
   for(int i = start; i < rates_total && !IsStopped(); i++)
     {
      double p = (high[i] + low[i] + close[i]) / 3.0;                       // typical price
      double v = (double)((InpRealVolume && volume[i] > 0) ? volume[i] : tick_volume[i]);
      bool   first = (i == 0 || AnchorId(time[i]) != AnchorId(time[i - 1]));

      SumV[i]   = v         + (first ? 0.0 : SumV[i - 1]);
      SumPV[i]  = p * v     + (first ? 0.0 : SumPV[i - 1]);
      SumPPV[i] = p * p * v + (first ? 0.0 : SumPPV[i - 1]);

      // The first bar of a session stays empty, so the line breaks there
      // instead of jumping from the old session to the new one.
      if(first || SumV[i] <= 0.0)
        {
         BufVwap[i] = BufUp1[i] = BufDn1[i] = BufUp2[i] = BufDn2[i] = EMPTY_VALUE;
         continue;
        }
      double vwap = SumPV[i] / SumV[i];
      double var  = SumPPV[i] / SumV[i] - vwap * vwap;
      double dev  = (var > 0.0) ? MathSqrt(var) : 0.0;
      BufVwap[i] = vwap;
      BufUp1[i]  = vwap + InpBand1 * dev;
      BufDn1[i]  = vwap - InpBand1 * dev;
      BufUp2[i]  = vwap + InpBand2 * dev;
      BufDn2[i]  = vwap - InpBand2 * dev;
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
