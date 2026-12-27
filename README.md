# Free MetaTrader 5 tools

Six small MQL5 programs with readable source code, by [Expert MQL](https://expert-mql-metatrader.ir/). Every program has a guide in Persian with pictures, settings, tests and limits.

| Program | Type | What it does | Guide (Persian) |
|---|---|---|---|
| [SessionVWAP](Indicators/SessionVWAP.mq5) | Indicator | Volume weighted average price that starts again every day, week or month, with two standard deviation bands | [VWAP](https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-vwap-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/) |
| [GapMarker](Indicators/GapMarker.mq5) | Indicator | Marks the price gaps after a market break and shows whether each one was filled | [Gaps](https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%DA%AF%D9%BE-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/) |
| [ShamsiClock](Indicators/ShamsiClock.mq5) | Indicator | Persian (Shamsi) dates and a Tehran clock on the chart | [Persian date](https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D8%AA%D8%A7%D8%B1%DB%8C%D8%AE-%D8%B4%D9%85%D8%B3%DB%8C-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/) |
| [SpreadMeter](Indicators/SpreadMeter.mq5) | Indicator | Spread of every bar, the live spread with the cost of one lot, and an alert above a limit | [Spread](https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D8%A7%D8%B3%D9%BE%D8%B1%D8%AF-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/) |
| [ConfirmedFractals](Indicators/ConfirmedFractals.mq5) | Indicator | Bill Williams fractals that are drawn only after the right-hand bars have closed, so they do not repaint; lines for the last fractal high and low, and alerts | [Fractals](https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D9%81%D8%B1%D8%A7%DA%A9%D8%AA%D8%A7%D9%84-%D8%BA%DB%8C%D8%B1-%D8%A7%D8%B5%D9%84%D8%A7%D8%AD%DB%8C/) |
| [AutoStopTarget](Experts/AutoStopTarget.mq5) | Expert Advisor | Gives every position without a stop loss or take profit one of each; it never opens or closes a trade | [Automatic stop loss](https://expert-mql-metatrader.ir/blog/%D8%A7%DA%A9%D8%B3%D9%BE%D8%B1%D8%AA-%D8%AD%D8%AF-%D8%B6%D8%B1%D8%B1-%D9%88-%D8%AD%D8%AF-%D8%B3%D9%88%D8%AF-%D8%AE%D9%88%D8%AF%DA%A9%D8%A7%D8%B1/) |

## Install

1. In MetaTrader 5 open **File > Open Data Folder**.
2. Copy the `.mq5` file into `MQL5/Indicators` or `MQL5/Experts`.
3. Open the file in MetaEditor and press **F7**. The log must say `0 errors`.
4. In the Navigator window choose **Refresh** and drag the program onto a chart.

## What was tested and what was not

All six compile in MetaEditor build 6182 with 0 errors and 0 warnings (the first five on 26 December 2026, ConfirmedFractals on 27 December 2026).

- **SessionVWAP:** all five lines were equal to a separate calculation on 3,440 bars of EURUSD M15.
- **GapMarker:** all 73 gaps it drew on four pairs were equal to a separate search.
- **ShamsiClock:** the date conversion was equal to the ICU reference calendar on 48,000 days.
- **SpreadMeter:** the bars and the average were equal to the data of the terminal.
- **ConfirmedFractals:** in the Strategy Tester (11.25 million ticks, EURUSD, GBPUSD, USDJPY and XAUUSD H1 for a year, EURUSD M15 with real ticks) no arrow disappeared and the final arrows were equal to the built-in Fractals, which removed about one in five of the arrows it had shown on the open bar.
- **AutoStopTarget:** tested in the Strategy Tester with 10,944 new trades and 1,824 trades that were already open. It has not been run on a demo or live account yet.
- The market was closed during the chart tests, so alerts on live prices have not been seen.

## Before you use AutoStopTarget

It also gives a stop loss and a take profit to manual positions that are already open on the same symbol, measured from their entry price. Look at them first and try the program on a demo account. Put it on one chart per symbol: on two charts of the same symbol both copies may act on the same trade.

## راهنمای فارسی

<div dir="rtl">

شش برنامهٔ کوچک و رایگان برای متاتریدر ۵ با کد خوانا، از <a href="https://expert-mql-metatrader.ir/">Expert MQL</a>:

<ul>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-vwap-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/">اندیکاتور VWAP</a> با دو باند انحراف معیار</li>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%DA%AF%D9%BE-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/">اندیکاتور گپ</a> که پر شدن هر گپ را هم نشان می‌دهد</li>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D8%AA%D8%A7%D8%B1%DB%8C%D8%AE-%D8%B4%D9%85%D8%B3%DB%8C-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/">تاریخ شمسی و ساعت تهران</a> روی نمودار</li>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D8%A7%D8%B3%D9%BE%D8%B1%D8%AF-%D9%85%D8%AA%D8%A7%D8%AA%D8%B1%DB%8C%D8%AF%D8%B1-5/">اندیکاتور اسپرد</a> با هزینهٔ هر لات و هشدار</li>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%D9%86%D8%AF%DB%8C%DA%A9%D8%A7%D8%AA%D9%88%D8%B1-%D9%81%D8%B1%D8%A7%DA%A9%D8%AA%D8%A7%D9%84-%D8%BA%DB%8C%D8%B1-%D8%A7%D8%B5%D9%84%D8%A7%D8%AD%DB%8C/">اندیکاتور فراکتال بدون ریپینت</a> با خط آخرین سقف و کف و هشدار</li>
<li><a href="https://expert-mql-metatrader.ir/blog/%D8%A7%DA%A9%D8%B3%D9%BE%D8%B1%D8%AA-%D8%AD%D8%AF-%D8%B6%D8%B1%D8%B1-%D9%88-%D8%AD%D8%AF-%D8%B3%D9%88%D8%AF-%D8%AE%D9%88%D8%AF%DA%A9%D8%A7%D8%B1/">اکسپرت حد ضرر و حد سود خودکار</a></li>
</ul>

روش نصب، تنظیم‌ها، آزمون‌ها و محدودیت‌های هر برنامه در صفحهٔ خودش نوشته شده است.

</div>

## License

[MIT](LICENSE). Trading carries a risk of losing money. Nothing here is advice to buy or sell.
