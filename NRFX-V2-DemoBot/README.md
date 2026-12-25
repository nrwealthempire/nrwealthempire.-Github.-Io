# NRFX V2 Demo Trading Bot — First Test Build

**Status:** DEMO-ONLY prototype. Not approved for live trading.

## What this build does
- Converts the NRFX ELITE signal rules to an MT5 Expert Advisor.
- Uses closed M10 candles and the EMA 9 / EMA 21 / EMA 200, RSI 14, MACD 12/26/9 and ATR 14 rules.
- Enters only when a bullish or bearish setup first becomes true.
- Calculates position size from the smaller of 0.5% equity or R25.
- Uses an ATR x 1.5 stop and a 3R take-profit.
- Moves the stop to breakeven after price reaches +1R.
- Limits the EA to two entries per server day. It checks net daily P/L on every tick; at -R50 it attempts to close its own open positions and blocks further entries.
- Supports Gold, US30 and NAS100-family symbol prefixes.

## Hard safety restrictions
- The EA refuses to initialize unless the account is a MetaTrader **DEMO** account.
- The EA refuses to initialize unless the account currency is **ZAR**.
- There is no input switch to enable live trading.
- This is an initial prototype. It has not yet been compiled in MetaEditor or tested in Strategy Tester / on a demo account.
- The R50 daily stop is an emergency software guard that attempts to close this EA's positions and lock further entries. It is not a guarantee: slippage, gaps, rejected closes, disconnections or execution delays can cause losses beyond R50.
- Daily P/L and entry count are based on this EA's magic number. Do not run multiple unrelated EAs using the same magic number.

## Install on a Windows MT5 terminal
1. Log in to an Exness **demo** account whose deposit currency is ZAR.
2. In MT5 choose **File → Open Data Folder**.
3. Open **MQL5 → Experts** and copy `NRFX_V2_Demo_EA.mq5` there.
4. Open MetaEditor, open the file and press **Compile**.
5. Return to MT5, right-click **Expert Advisors → Refresh**.
6. Open an M10 chart for the broker's exact Gold symbol, attach the EA and allow Algo Trading.
7. Repeat on separate M10 charts for the broker's US30 and NAS100 symbols. The EA checks symbol prefixes; if your broker uses a different name, do not alter the guard until the exact symbol is confirmed.
8. Keep the terminal running. Do not connect a live account.

## Demo test checklist
- Confirm MT5 account type says Demo and currency says ZAR.
- Confirm the EA's Experts log says “NRFX V2 DEMO EA ready”.
- Confirm the EA is blocked if attached to a non-approved symbol or non-ZAR / non-demo account.
- Run the MT5 Strategy Tester on each instrument and compare signal timestamps with NRFX ELITE on TradingView.
- Forward-test on demo for at least 20 trading sessions before considering any next stage.
- Record every signal, skipped trade, order, spread, slippage, stop, target, daily P/L and rule breach.

## Known limitations in v1.00
- No AI model is trained in this build. It is a deterministic rule-based EA; the “hybrid” learning stage will initially mean collecting and reviewing structured trade outcomes, not letting a model rewrite strategy or risk settings.
- No external TradingView webhook is required; the EA calculates the same indicator rules directly in MT5.
- It does not connect to ChatGPT or expose broker credentials.
- One open NRFX position at a time is allowed across charts sharing this magic number.
- TP1/TP2 partial exits are not implemented yet; this first test build uses breakeven at +1R and a full exit at +3R.
- The code must be compiled and independently reviewed in MetaEditor before any demo forward test.
