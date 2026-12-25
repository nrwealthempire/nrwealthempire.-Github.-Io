//+------------------------------------------------------------------+
//| NRFX V2 DEMO EA                                                  |
//| NR Wealth Empire / Nawty Romeo FX                                |
//| DEMO-ONLY safety build. Real accounts are deliberately blocked.  |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "NRFX V2 rule-based demo EA. DEMO accounts and ZAR currency only."

#include <Trade/Trade.mqh>
CTrade trade;

// Strategy settings — aligned with NRFX ELITE Pine Script
input ENUM_TIMEFRAMES InpSignalTF       = PERIOD_M10;
input int             InpFastEMA         = 9;
input int             InpSlowEMA         = 21;
input int             InpTrendEMA        = 200;
input int             InpRSILength       = 14;
input double          InpRSIBuyMin       = 52.0;
input double          InpRSISellMax      = 48.0;
input int             InpMACDFast        = 12;
input int             InpMACDSlow        = 26;
input int             InpMACDSignal      = 9;
input int             InpATRLength       = 14;
input double          InpATRStopMultiple = 1.5;
input double          InpTakeProfitR     = 3.0;

// NRFX V2 risk controls — account currency must be ZAR
input double          InpDailyLossLimitZAR = 50.0;
input double          InpMaxRiskPerTradeZAR = 25.0;
input double          InpRiskPercent        = 0.50;
input int             InpMaxTradesPerDay    = 2;
input ulong           InpMagicNumber        = 25122026;
input int             InpMaxSlippagePoints  = 30;

// Instrument permissions. Symbol prefixes are checked to allow broker suffixes.
input bool            InpEnableGold = true;
input bool            InpEnableUS30 = true;
input bool            InpEnableNAS100 = true;

int hFast = INVALID_HANDLE;
int hSlow = INVALID_HANDLE;
int hTrend = INVALID_HANDLE;
int hRSI = INVALID_HANDLE;
int hMACD = INVALID_HANDLE;
int hATR = INVALID_HANDLE;
datetime lastBarTime = 0;

//+------------------------------------------------------------------+
int OnInit()
{
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
   {
      Print("NRFX V2 DEMO EA BLOCKED: this EA runs on DEMO accounts only.");
      return INIT_FAILED;
   }
   if(AccountInfoString(ACCOUNT_CURRENCY) != "ZAR")
   {
      Print("NRFX V2 DEMO EA BLOCKED: account currency must be ZAR. Current: ",
            AccountInfoString(ACCOUNT_CURRENCY));
      return INIT_FAILED;
   }
   if(!IsAllowedSymbol(_Symbol))
   {
      Print("NRFX V2 DEMO EA BLOCKED: symbol is not enabled in NRFX V2: ", _Symbol);
      return INIT_FAILED;
   }

   hFast  = iMA(_Symbol, InpSignalTF, InpFastEMA, 0, MODE_EMA, PRICE_CLOSE);
   hSlow  = iMA(_Symbol, InpSignalTF, InpSlowEMA, 0, MODE_EMA, PRICE_CLOSE);
   hTrend = iMA(_Symbol, InpSignalTF, InpTrendEMA, 0, MODE_EMA, PRICE_CLOSE);
   hRSI   = iRSI(_Symbol, InpSignalTF, InpRSILength, PRICE_CLOSE);
   hMACD  = iMACD(_Symbol, InpSignalTF, InpMACDFast, InpMACDSlow, InpMACDSignal, PRICE_CLOSE);
   hATR   = iATR(_Symbol, InpSignalTF, InpATRLength);

   if(hFast == INVALID_HANDLE || hSlow == INVALID_HANDLE ||
      hTrend == INVALID_HANDLE || hRSI == INVALID_HANDLE ||
      hMACD == INVALID_HANDLE || hATR == INVALID_HANDLE)
   {
      Print("NRFX V2 DEMO EA: failed to create one or more indicator handles. Error=", GetLastError());
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpMaxSlippagePoints);
   trade.SetTypeFillingBySymbol(_Symbol);
   lastBarTime = iTime(_Symbol, InpSignalTF, 0);

   Print("NRFX V2 DEMO EA ready on ", _Symbol, " / ", EnumToString(InpSignalTF),
         ". DEMO ONLY. Daily loss lock: R", DoubleToString(InpDailyLossLimitZAR, 2),
         "; max entries/day: ", InpMaxTradesPerDay, ".");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(hFast  != INVALID_HANDLE) IndicatorRelease(hFast);
   if(hSlow  != INVALID_HANDLE) IndicatorRelease(hSlow);
   if(hTrend != INVALID_HANDLE) IndicatorRelease(hTrend);
   if(hRSI   != INVALID_HANDLE) IndicatorRelease(hRSI);
   if(hMACD  != INVALID_HANDLE) IndicatorRelease(hMACD);
   if(hATR   != INVALID_HANDLE) IndicatorRelease(hATR);
}

//+------------------------------------------------------------------+
void OnTick()
{
   ManageBreakEven();

   // Check the daily loss guard on every incoming tick, not only at candle open.
   if(!DemoAndCurrencyGuard()) return;
   if(TodayNetPL() <= -InpDailyLossLimitZAR)
   {
      Print("NRFX V2: daily loss limit reached. Closing EA positions and locking new entries. Net P/L = R",
            DoubleToString(TodayNetPL(), 2));
      CloseAllNRFXPositions();
      return;
   }

   datetime currentBar = iTime(_Symbol, InpSignalTF, 0);
   if(currentBar == 0 || currentBar == lastBarTime) return;
   lastBarTime = currentBar;

   if(!DemoAndCurrencyGuard()) return;
   if(!IsAllowedSymbol(_Symbol)) return;
   if(CountEntriesToday() >= InpMaxTradesPerDay)
   {
      Print("NRFX V2: daily trade limit reached.");
      return;
   }
   if(TodayNetPL() <= -InpDailyLossLimitZAR)
   {
      Print("NRFX V2: daily loss lock activated. Net P/L = R", DoubleToString(TodayNetPL(), 2));
      return;
   }
   if(HasOpenNRFXPosition()) return;

   bool buySignal = false, sellSignal = false;
   double atr = 0.0;
   if(!ReadClosedBarSignal(buySignal, sellSignal, atr)) return;
   if(!buySignal && !sellSignal) return;

   ExecuteSignal(buySignal, atr);
}

//+------------------------------------------------------------------+
bool DemoAndCurrencyGuard()
{
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) return false;
   if(AccountInfoString(ACCOUNT_CURRENCY) != "ZAR") return false;
   return true;
}

//+------------------------------------------------------------------+
bool IsAllowedSymbol(const string symbol)
{
   string s = symbol;
   StringToUpper(s);

   if(InpEnableGold && (StringFind(s, "XAUUSD") == 0 || StringFind(s, "GOLD") == 0))
      return true;
   if(InpEnableUS30 && (StringFind(s, "US30") == 0 || StringFind(s, "DJ30") == 0))
      return true;
   if(InpEnableNAS100 && (StringFind(s, "NAS100") == 0 ||
                          StringFind(s, "USTEC") == 0 ||
                          StringFind(s, "US100") == 0))
      return true;
   return false;
}

//+------------------------------------------------------------------+
// Uses only fully closed candles. A signal fires when a setup first
// becomes true, matching the transition logic in NRFX ELITE Pine.
bool ReadClosedBarSignal(bool &buySignal, bool &sellSignal, double &atrValue)
{
   buySignal = false;
   sellSignal = false;

   if(Bars(_Symbol, InpSignalTF) < InpTrendEMA + 10) return false;

   double fast1[1], fast2[1], slow1[1], slow2[1], trend1[1];
   double rsi1[1], macdMain1[1], macdSignal1[1], atr1[1];
   double close1 = iClose(_Symbol, InpSignalTF, 1);
   double close2 = iClose(_Symbol, InpSignalTF, 2);

   if(close1 <= 0 || close2 <= 0) return false;
   if(CopyBuffer(hFast, 0, 1, 1, fast1) != 1) return false;
   if(CopyBuffer(hFast, 0, 2, 1, fast2) != 1) return false;
   if(CopyBuffer(hSlow, 0, 1, 1, slow1) != 1) return false;
   if(CopyBuffer(hSlow, 0, 2, 1, slow2) != 1) return false;
   if(CopyBuffer(hTrend, 0, 1, 1, trend1) != 1) return false;
   if(CopyBuffer(hRSI, 0, 1, 1, rsi1) != 1) return false;
   if(CopyBuffer(hMACD, 0, 1, 1, macdMain1) != 1) return false;
   if(CopyBuffer(hMACD, 1, 1, 1, macdSignal1) != 1) return false;
   if(CopyBuffer(hATR, 0, 1, 1, atr1) != 1) return false;

   double hist1 = macdMain1[0] - macdSignal1[0];

   bool bull1 = close1 > fast1[0] && fast1[0] > slow1[0] &&
                close1 > trend1[0] && rsi1[0] >= InpRSIBuyMin &&
                macdMain1[0] > macdSignal1[0] && hist1 > 0.0;

   bool bear1 = close1 < fast1[0] && fast1[0] < slow1[0] &&
                close1 < trend1[0] && rsi1[0] <= InpRSISellMax &&
                macdMain1[0] < macdSignal1[0] && hist1 < 0.0;

   // Rebuild the previous closed candle's setup to detect the first bar only.
   double trend2[1], rsi2[1], macdMain2[1], macdSignal2[1];
   if(CopyBuffer(hTrend, 0, 2, 1, trend2) != 1) return false;
   if(CopyBuffer(hRSI, 0, 2, 1, rsi2) != 1) return false;
   if(CopyBuffer(hMACD, 0, 2, 1, macdMain2) != 1) return false;
   if(CopyBuffer(hMACD, 1, 2, 1, macdSignal2) != 1) return false;

   bool bull2 = close2 > fast2[0] && fast2[0] > slow2[0] &&
                close2 > trend2[0] && rsi2[0] >= InpRSIBuyMin &&
                macdMain2[0] > macdSignal2[0] &&
                (macdMain2[0] - macdSignal2[0]) > 0.0;

   bool bear2 = close2 < fast2[0] && fast2[0] < slow2[0] &&
                close2 < trend2[0] && rsi2[0] <= InpRSISellMax &&
                macdMain2[0] < macdSignal2[0] &&
                (macdMain2[0] - macdSignal2[0]) < 0.0;

   buySignal = bull1 && !bull2;
   sellSignal = bear1 && !bear2;
   atrValue = atr1[0];
   return (atrValue > 0.0);
}

//+------------------------------------------------------------------+
void ExecuteSignal(const bool isBuy, const double atr)
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return;

   double entry = isBuy ? tick.ask : tick.bid;
   double stopDistance = atr * InpATRStopMultiple;
   double sl = isBuy ? entry - stopDistance : entry + stopDistance;
   double tp = isBuy ? entry + stopDistance * InpTakeProfitR
                     : entry - stopDistance * InpTakeProfitR;

   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   sl = NormalizeDouble(sl, digits);
   tp = NormalizeDouble(tp, digits);

   double riskBudget = MathMin(InpMaxRiskPerTradeZAR,
                               AccountInfoDouble(ACCOUNT_EQUITY) * InpRiskPercent / 100.0);
   double oneLotLoss = 0.0;
   ENUM_ORDER_TYPE orderType = isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(!OrderCalcProfit(orderType, _Symbol, 1.0, entry, sl, oneLotLoss))
   {
      Print("NRFX V2: could not calculate trade risk. Error=", GetLastError());
      return;
   }
   oneLotLoss = MathAbs(oneLotLoss);
   if(oneLotLoss <= 0.0 || riskBudget <= 0.0) return;

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(step <= 0.0 || minLot <= 0.0) return;

   double rawLots = riskBudget / oneLotLoss;
   double lots = MathFloor(rawLots / step) * step;
   int volDigits = VolumeDigits(step);
   lots = NormalizeDouble(lots, volDigits);

   if(lots < minLot)
   {
      Print("NRFX V2: minimum lot would exceed the R", DoubleToString(riskBudget, 2),
            " risk budget. Trade skipped.");
      return;
   }
   lots = MathMin(lots, maxLot);

   double estimatedRisk = oneLotLoss * lots;
   if(estimatedRisk > riskBudget + 0.01)
   {
      Print("NRFX V2: calculated volume exceeds risk budget. Trade skipped.");
      return;
   }

   bool sent = false;
   if(isBuy)
      sent = trade.Buy(lots, _Symbol, 0.0, sl, tp, "NRFX V2 DEMO BUY");
   else
      sent = trade.Sell(lots, _Symbol, 0.0, sl, tp, "NRFX V2 DEMO SELL");

   if(sent && (trade.ResultRetcode() == TRADE_RETCODE_DONE ||
               trade.ResultRetcode() == TRADE_RETCODE_PLACED))
   {
      Print("NRFX V2 DEMO ", (isBuy ? "BUY" : "SELL"), " opened. Symbol=", _Symbol,
            " Lots=", DoubleToString(lots, volDigits),
            " Estimated risk=R", DoubleToString(estimatedRisk, 2),
            " SL=", DoubleToString(sl, digits), " TP3=", DoubleToString(tp, digits));
   }
   else
   {
      Print("NRFX V2 order rejected. Retcode=", trade.ResultRetcode(),
            " ", trade.ResultRetcodeDescription());
   }
}

//+------------------------------------------------------------------+
int VolumeDigits(const double step)
{
   int d = 0;
   double v = step;
   while(d < 8 && MathAbs(v - MathRound(v)) > 0.00000001)
   {
      v *= 10.0;
      d++;
   }
   return d;
}

//+------------------------------------------------------------------+
int CountEntriesToday()
{
   datetime from = ServerDayStart();
   if(!HistorySelect(from, TimeCurrent())) return 0;

   int count = 0;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) continue;
      if((ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagicNumber) continue;
      if((ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY) == DEAL_ENTRY_IN)
         count++;
   }
   return count;
}

//+------------------------------------------------------------------+
double TodayNetPL()
{
   datetime from = ServerDayStart();
   if(!HistorySelect(from, TimeCurrent())) return 0.0;

   double net = 0.0;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) continue;
      if((ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagicNumber) continue;
      net += HistoryDealGetDouble(deal, DEAL_PROFIT);
      net += HistoryDealGetDouble(deal, DEAL_SWAP);
      net += HistoryDealGetDouble(deal, DEAL_COMMISSION);
   }

   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      net += PositionGetDouble(POSITION_PROFIT);
      net += PositionGetDouble(POSITION_SWAP);
   }
   return net;
}

//+------------------------------------------------------------------+
datetime ServerDayStart()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   dt.hour = 0;
   dt.min = 0;
   dt.sec = 0;
   return StructToTime(dt);
}

//+------------------------------------------------------------------+
void CloseAllNRFXPositions()
{
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      if(!trade.PositionClose(ticket))
         Print("NRFX V2: emergency close failed for position ", ticket,
               ". Retcode=", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
   }
}

//+------------------------------------------------------------------+
bool HasOpenNRFXPosition()
{
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         return true;
   }
   return false;
}

//+------------------------------------------------------------------+
// At +1R, move the protective stop to entry. TP remains at +3R.
// This is deliberately simple for the first demo build.
void ManageBreakEven()
{
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

      long type = PositionGetInteger(POSITION_TYPE);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl = PositionGetDouble(POSITION_SL);
      double tp = PositionGetDouble(POSITION_TP);
      if(sl <= 0.0 || open <= 0.0) continue;

      // Original risk distance is reconstructed from current SL while it is still
      // on the loss side. Once at breakeven, no further modification is needed.
      double initialRisk = MathAbs(open - sl);
      if(initialRisk <= 0.0) continue;

      MqlTick tick;
      if(!SymbolInfoTick(_Symbol, tick)) continue;
      double current = (type == POSITION_TYPE_BUY) ? tick.bid : tick.ask;
      double oneR = (type == POSITION_TYPE_BUY) ? open + initialRisk
                                                : open - initialRisk;
      bool reached = (type == POSITION_TYPE_BUY) ? current >= oneR : current <= oneR;
      bool stillRiskSide = (type == POSITION_TYPE_BUY) ? sl < open : sl > open;
      if(reached && stillRiskSide)
      {
         int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
         double newSL = NormalizeDouble(open, digits);
         if(trade.PositionModify(ticket, newSL, tp))
            Print("NRFX V2: stop moved to breakeven for position ", ticket);
      }
   }
}
//+------------------------------------------------------------------+
