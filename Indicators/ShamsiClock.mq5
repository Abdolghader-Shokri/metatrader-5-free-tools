//+------------------------------------------------------------------+
//| ShamsiClock.mq5                                                  |
//| Tehran time and the Persian (Shamsi) date on the chart: a live  |
//| clock, the date under every day and the date of the bar under   |
//| the mouse. Educational sample.                                   |
//+------------------------------------------------------------------+
#property copyright "expert-mql-metatrader.ir"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

enum ENUM_DST_RULE
  {
   DST_AUTO,    // Found from the price history
   DST_US,      // US rule (server follows the New York close)
   DST_EU,      // European rule
   DST_NONE     // The server clock never changes
  };

input ENUM_DST_RULE InpServerDst = DST_AUTO;     // Summer time of the broker's server
input bool          InpShowDays  = true;         // Write the date under every day (H4 and below)
input color         InpColor     = clrGoldenrod; // Text colour
input int           InpFontSize  = 10;           // Font size

#define PFX        "SHAM_"
#define TEHRAN_UTC 12600    // +3:30; Iran stopped changing its clocks in autumn 2022

ENUM_DST_RULE g_rule  = DST_AUTO;   // the rule in use; DST_AUTO = not found yet
int           g_tries = 0;          // seconds spent on finding it

string g_weekday[7] =
  {
   "یکشنبه",
   "دوشنبه",
   "سه‌شنبه",
   "چهارشنبه",
   "پنجشنبه",
   "جمعه",
   "شنبه"
  };
string g_month[12] =
  {
   "فروردین",
   "اردیبهشت",
   "خرداد",
   "تیر",
   "مرداد",
   "شهریور",
   "مهر",
   "آبان",
   "آذر",
   "دی",
   "بهمن",
   "اسفند"
  };

//--- calendar ------------------------------------------------------

// Leap years of the 33-year cycle; it matches the official calendar for all years in use today.
bool ShamsiLeap(const int year)
  {
   int k = year % 33;
   return(k == 1 || k == 5 || k == 9 || k == 13 || k == 17 || k == 22 || k == 26 || k == 30);
  }

void ToShamsi(const datetime t, int &year, int &month, int &day)
  {
   long n = (long)t / 86400 - 1540;             // days since 1 Farvardin 1353 (21 March 1974)
   long cycle = n / 12053;                      // 33 years are 12053 days
   if(n % 12053 < 0)
      cycle--;
   int left = (int)(n - cycle * 12053);
   year = 1353 + 33 * (int)cycle;
   while(left >= (ShamsiLeap(year) ? 366 : 365))
     {
      left -= ShamsiLeap(year) ? 366 : 365;
      year++;
     }
   if(left < 186)                               // six months of 31 days
     {
      month = left / 31 + 1;
      day   = left % 31 + 1;
     }
   else                                         // then months of 30 days
     {
      left -= 186;
      month = left / 30 + 7;
      day   = left % 30 + 1;
     }
  }

//--- clocks --------------------------------------------------------

// 00:00 of the n-th Sunday of a month; n = 0 means the last Sunday.
datetime SundayOf(const int year, const int month, const int n)
  {
   MqlDateTime m = {};
   m.year = year;
   m.mon  = (n > 0) ? month : month % 12 + 1;
   m.day  = 1;
   datetime first = StructToTime(m);
   TimeToStruct(first, m);
   int toSunday = (7 - m.day_of_week) % 7;
   if(n > 0)
      return(first + (toSunday + 7 * (n - 1)) * 86400);
   return(first + (toSunday - 7) * 86400);
  }

bool IsSummer(const datetime utc)
  {
   if(g_rule == DST_NONE)
      return(false);
   MqlDateTime m;
   TimeToStruct(utc, m);
   if(g_rule == DST_EU)             // last Sunday of March, last Sunday of October, 01:00 UTC
      return(utc >= SundayOf(m.year, 3, 0) + 3600 && utc < SundayOf(m.year, 10, 0) + 3600);
   // US rule: second Sunday of March, first Sunday of November, 02:00 New York
   return(utc >= SundayOf(m.year, 3, 2) + 7 * 3600 && utc < SundayOf(m.year, 11, 1) + 6 * 3600);
  }

// Server time of a bar to UTC. "offset" is the server's present distance from UTC in seconds.
datetime ServerToUtc(const datetime server, const int offset, const bool summerNow)
  {
   datetime utc = server - offset;
   bool summerThen = IsSummer(utc);
   if(summerThen && !summerNow)
      utc -= 3600;
   if(!summerThen && summerNow)
      utc += 3600;
   return(utc);
  }

int ServerOffset()
  {
   return((int)MathRound((double)(TimeTradeServer() - TimeGMT()) / 900.0) * 900);
  }

//--- the summer time rule of the server ------------------------------
// Forex closes on Friday at 17:00 New York. America and Europe change their clocks on different Sundays,
// so the last bars of the Fridays around those Sundays show the rule: the closing hour never moves
// (US rule), moves only between the two Sundays (European rule) or stays moved (no summer time).

bool IsForex(const string symbol)
  {
   long mode = SymbolInfoInteger(symbol, SYMBOL_TRADE_CALC_MODE);
   return(mode == SYMBOL_CALC_MODE_FOREX || mode == SYMBOL_CALC_MODE_FOREX_NO_LEVERAGE);
  }

// Hour of the last H1 bar of two Fridays, the later one of the two (a holiday may end earlier); -1 = not known.
int LastHour(const string symbol, const datetime friday1, const datetime friday2)
  {
   int      best = -1;
   datetime bars[];
   for(int k = 0; k < 2; k++)
     {
      datetime friday = (k == 0) ? friday1 : friday2;
      int n = CopyTime(symbol, PERIOD_H1, friday + 12 * 3600, friday + 30 * 3600, bars);
      if(n > 0)
         best = MathMax(best, (int)((bars[n - 1] - friday) / 3600));
     }
   return(best < 30 ? best : -1);              // still trading on Saturday morning: no weekly close
  }

ENUM_DST_RULE RuleAround(const string symbol, const int year, const bool spring)
  {
   datetime us    = spring ? SundayOf(year, 3, 2) : SundayOf(year, 11, 1);
   datetime eu    = spring ? SundayOf(year, 3, 0) : SundayOf(year, 10, 0);
   datetime first = MathMin(us, eu), last = MathMax(us, eu);
   if(TimeGMT() < last + 14 * 86400)
      return(DST_AUTO);                         // these weeks are not over yet
   int before  = LastHour(symbol, first - 2 * 86400, first - 9 * 86400);
   int between = LastHour(symbol, first + 5 * 86400, last - 2 * 86400);
   int after   = LastHour(symbol, last + 5 * 86400, last + 12 * 86400);
   if(before < 0 || between < 0 || after < 0)
      return(DST_AUTO);
   if(between == before && after == before)
      return(DST_US);
   if(between == before - 1 && after == before)
      return(DST_EU);
   if(spring ? (between == before - 1 && after == between) : (between == before && after == before + 1))
      return(DST_NONE);
   return(DST_AUTO);
  }

void FindRule()
  {
   string symbol = _Symbol;
   for(int i = 0; i < SymbolsTotal(true) && !IsForex(symbol); i++)
      symbol = SymbolName(i, true);             // gold, indices and crypto may close at other hours
   MqlDateTime now;
   TimeToStruct(TimeGMT(), now);
   for(int k = 0; k < 4 && g_rule == DST_AUTO && IsForex(symbol); k++)
      g_rule = RuleAround(symbol, now.year - k / 2, k % 2 == 1);   // newest autumn, newest spring, the year before
   if(g_rule != DST_AUTO)
      Print("Summer time of the server, found from ", symbol, ": ", EnumToString(g_rule));
   else
      if(++g_tries >= 60)                       // the history may need some seconds to arrive
        {
         g_rule = DST_US;
         Print("Summer time of the server not found: the US rule is used. Set InpServerDst by hand if it is wrong.");
        }
  }

//--- text ----------------------------------------------------------

string PersianDigits(string s)
  {
   for(int i = 0; i < StringLen(s); i++)
     {
      ushort c = StringGetCharacter(s, i);
      if(c >= '0' && c <= '9')
         StringSetCharacter(s, i, (ushort)(c - '0' + 0x06F0));
     }
   return(s);
  }

string ShamsiText(const datetime tehran, const bool longForm)
  {
   int y, m, d;
   ToShamsi(tehran, y, m, d);
   MqlDateTime t;
   TimeToStruct(tehran, t);
   string s = IntegerToString(d) + " " + g_month[m - 1];
   if(longForm)
      s = g_weekday[t.day_of_week] + " " + s + " " + IntegerToString(y);
   // The mark U+200F keeps the order from right to left also when the text starts with a number.
   return(ShortToString(0x200F) + PersianDigits(s));
  }

void PutLabel(const string name, const ENUM_BASE_CORNER corner, const ENUM_ANCHOR_POINT anchor,
              const int x, const int y, const string text)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_COLOR, InpColor);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
      ObjectSetString(0, name, OBJPROP_FONT, "Tahoma");
      ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
     }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
  }

//--- drawing -------------------------------------------------------

void DrawDays()
  {
   ObjectsDeleteAll(0, PFX + "D");
   if(!InpShowDays || PeriodSeconds(_Period) > PeriodSeconds(PERIOD_H4))
      return;
   int first = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR);
   int last  = MathMax(0, first - (int)ChartGetInteger(0, CHART_VISIBLE_BARS) + 1);
   double price = ChartGetDouble(0, CHART_PRICE_MIN);
   int nextX = 0;                               // where the next date may start
   TextSetFont("Tahoma", -10 * InpFontSize);
   for(int i = first; i >= last; i--)
     {
      datetime t = iTime(_Symbol, _Period, i), before = iTime(_Symbol, _Period, i + 1);
      if(t == 0 || (long)t / 86400 == (long)before / 86400)
         continue;                              // not the first bar of a server day
      int x, y;
      if(!ChartTimePriceToXY(0, 0, t, price, x, y) || x < nextX)
         continue;                              // no room beside the date before it
      string text = ShamsiText(t, false);
      uint width = 0, height = 0;
      TextGetSize(text, width, height);
      PutLabel(PFX + "D" + IntegerToString((long)t), CORNER_LEFT_LOWER, ANCHOR_LEFT_LOWER, x + 3, 4, text);
      nextX = x + (int)width + 10;
     }
  }

void DrawClock()
  {
   datetime tehran = TimeGMT() + TEHRAN_UTC;
   PutLabel(PFX + "clock", CORNER_RIGHT_UPPER, ANCHOR_RIGHT_UPPER, 12, 22,
            ShamsiText(tehran, true) + "  " + PersianDigits(TimeToString(tehran, TIME_SECONDS)));
  }

//--- events --------------------------------------------------------

int OnInit()
  {
   ObjectsDeleteAll(0, PFX);                    // left by the copy that ran on the last timeframe
   g_rule = InpServerDst;
   IndicatorSetString(INDICATOR_SHORTNAME, "Shamsi Clock");
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   EventSetTimer(1);
   DrawClock();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(reason != REASON_CHARTCHANGE)             // on a new timeframe the new copy may already have drawn
      ObjectsDeleteAll(0, PFX);
  }

void OnTimer()
  {
   if(g_rule == DST_AUTO)
      FindRule();
   DrawClock();
   ChartRedraw(0);
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
      DrawDays();
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      int      window;
      datetime t;
      double   price;
      if(!ChartXYToTimePrice(0, (int)lparam, (int)dparam, window, t, price) || t == 0)
         return;
      int shift = iBarShift(_Symbol, _Period, t);
      if(shift < 0)
         return;
      datetime utc    = ServerToUtc(iTime(_Symbol, _Period, shift), ServerOffset(), IsSummer(TimeGMT()));
      datetime tehran = utc + TEHRAN_UTC;
      PutLabel(PFX + "bar", CORNER_RIGHT_UPPER, ANCHOR_RIGHT_UPPER, 12, 22 + 2 * InpFontSize,
               ShamsiText(tehran, true) + "  " + PersianDigits(TimeToString(tehran, TIME_MINUTES)));
     }
   ChartRedraw(0);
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
   if(rates_total != prev_calculated)           // a new bar, or the first call
      DrawDays();
   return(rates_total);
  }
//+------------------------------------------------------------------+
