//+------------------------------------------------------------------+
//|                                         surfista_002_curvas.mq5  |
//|          Curvas Tillson T3 usadas pelo Expert Advisor Surfista  |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 14
#property indicator_plots   2

#property indicator_label1  "T3 rapida"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDodgerBlue
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_label2  "T3 lenta"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrOrangeRed
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

input int                InpPeriodoRapido = 3;
input double             InpFatorRapido   = 0.50;
input int                InpPeriodoLento  = 5;
input double             InpFatorLento    = 0.50;
input ENUM_APPLIED_PRICE InpPrecoAplicado = PRICE_CLOSE;

double BufferRapida[];
double BufferLenta[];
double RapidaE1[], RapidaE2[], RapidaE3[], RapidaE4[], RapidaE5[], RapidaE6[];
double LentaE1[], LentaE2[], LentaE3[], LentaE4[], LentaE5[], LentaE6[];

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpPeriodoRapido < 1 || InpPeriodoLento < 1 ||
      InpFatorRapido < 0.0 || InpFatorRapido > 1.0 ||
      InpFatorLento < 0.0 || InpFatorLento > 1.0)
      return INIT_PARAMETERS_INCORRECT;

   SetIndexBuffer(0, BufferRapida, INDICATOR_DATA);
   SetIndexBuffer(1, BufferLenta, INDICATOR_DATA);
   SetIndexBuffer(2, RapidaE1, INDICATOR_CALCULATIONS);
   SetIndexBuffer(3, RapidaE2, INDICATOR_CALCULATIONS);
   SetIndexBuffer(4, RapidaE3, INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, RapidaE4, INDICATOR_CALCULATIONS);
   SetIndexBuffer(6, RapidaE5, INDICATOR_CALCULATIONS);
   SetIndexBuffer(7, RapidaE6, INDICATOR_CALCULATIONS);
   SetIndexBuffer(8, LentaE1, INDICATOR_CALCULATIONS);
   SetIndexBuffer(9, LentaE2, INDICATOR_CALCULATIONS);
   SetIndexBuffer(10, LentaE3, INDICATOR_CALCULATIONS);
   SetIndexBuffer(11, LentaE4, INDICATOR_CALCULATIONS);
   SetIndexBuffer(12, LentaE5, INDICATOR_CALCULATIONS);
   SetIndexBuffer(13, LentaE6, INDICATOR_CALCULATIONS);

   ArraySetAsSeries(BufferRapida, false);
   ArraySetAsSeries(BufferLenta, false);
   ArraySetAsSeries(RapidaE1, false);
   ArraySetAsSeries(RapidaE2, false);
   ArraySetAsSeries(RapidaE3, false);
   ArraySetAsSeries(RapidaE4, false);
   ArraySetAsSeries(RapidaE5, false);
   ArraySetAsSeries(RapidaE6, false);
   ArraySetAsSeries(LentaE1, false);
   ArraySetAsSeries(LentaE2, false);
   ArraySetAsSeries(LentaE3, false);
   ArraySetAsSeries(LentaE4, false);
   ArraySetAsSeries(LentaE5, false);
   ArraySetAsSeries(LentaE6, false);

   PlotIndexSetInteger(0, PLOT_DRAW_BEGIN, InpPeriodoRapido * 6);
   PlotIndexSetInteger(1, PLOT_DRAW_BEGIN, InpPeriodoLento * 6);
   PlotIndexSetInteger(0, PLOT_LINE_COLOR, clrDodgerBlue);
   PlotIndexSetInteger(1, PLOT_LINE_COLOR, clrOrangeRed);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   IndicatorSetString(INDICATOR_SHORTNAME,
                      StringFormat("Surfista T3 (%d/%.2f, %d/%.2f)",
                                   InpPeriodoRapido, InpFatorRapido,
                                   InpPeriodoLento, InpFatorLento));
   return INIT_SUCCEEDED;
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
   if(rates_total < MathMax(InpPeriodoRapido, InpPeriodoLento) * 6 + 3)
      return 0;

   ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   int inicio = (prev_calculated > 1 ? prev_calculated - 1 : 0);
   double alfaRapida = 2.0 / (InpPeriodoRapido + 1.0);
   double alfaLenta = 2.0 / (InpPeriodoLento + 1.0);

   double r1, r2, r3, r4;
   double l1, l2, l3, l4;
   ObterCoeficientes(InpFatorRapido, r1, r2, r3, r4);
   ObterCoeficientes(InpFatorLento, l1, l2, l3, l4);

   for(int i = inicio; i < rates_total; i++)
   {
      double preco = ObterPreco(i, open, high, low, close);

      if(i == 0)
      {
         RapidaE1[i] = preco;
         RapidaE2[i] = preco;
         RapidaE3[i] = preco;
         RapidaE4[i] = preco;
         RapidaE5[i] = preco;
         RapidaE6[i] = preco;
         LentaE1[i] = preco;
         LentaE2[i] = preco;
         LentaE3[i] = preco;
         LentaE4[i] = preco;
         LentaE5[i] = preco;
         LentaE6[i] = preco;
      }
      else
      {
         RapidaE1[i] = RapidaE1[i - 1] + alfaRapida * (preco - RapidaE1[i - 1]);
         RapidaE2[i] = RapidaE2[i - 1] + alfaRapida * (RapidaE1[i] - RapidaE2[i - 1]);
         RapidaE3[i] = RapidaE3[i - 1] + alfaRapida * (RapidaE2[i] - RapidaE3[i - 1]);
         RapidaE4[i] = RapidaE4[i - 1] + alfaRapida * (RapidaE3[i] - RapidaE4[i - 1]);
         RapidaE5[i] = RapidaE5[i - 1] + alfaRapida * (RapidaE4[i] - RapidaE5[i - 1]);
         RapidaE6[i] = RapidaE6[i - 1] + alfaRapida * (RapidaE5[i] - RapidaE6[i - 1]);

         LentaE1[i] = LentaE1[i - 1] + alfaLenta * (preco - LentaE1[i - 1]);
         LentaE2[i] = LentaE2[i - 1] + alfaLenta * (LentaE1[i] - LentaE2[i - 1]);
         LentaE3[i] = LentaE3[i - 1] + alfaLenta * (LentaE2[i] - LentaE3[i - 1]);
         LentaE4[i] = LentaE4[i - 1] + alfaLenta * (LentaE3[i] - LentaE4[i - 1]);
         LentaE5[i] = LentaE5[i - 1] + alfaLenta * (LentaE4[i] - LentaE5[i - 1]);
         LentaE6[i] = LentaE6[i - 1] + alfaLenta * (LentaE5[i] - LentaE6[i - 1]);
      }

      BufferRapida[i] = r1 * RapidaE6[i] + r2 * RapidaE5[i] +
                         r3 * RapidaE4[i] + r4 * RapidaE3[i];
      BufferLenta[i] = l1 * LentaE6[i] + l2 * LentaE5[i] +
                       l3 * LentaE4[i] + l4 * LentaE3[i];
   }

   return rates_total;
}

//+------------------------------------------------------------------+
void ObterCoeficientes(const double fator,
                       double &c1, double &c2, double &c3, double &c4)
{
   double b2 = fator * fator;
   double b3 = b2 * fator;
   c1 = -b3;
   c2 = 3.0 * b2 + 3.0 * b3;
   c3 = -6.0 * b2 - 3.0 * fator - 3.0 * b3;
   c4 = 1.0 + 3.0 * fator + 3.0 * b2 + b3;
}

//+------------------------------------------------------------------+
double ObterPreco(const int i,
                  const double &open[],
                  const double &high[],
                  const double &low[],
                  const double &close[])
{
   if(InpPrecoAplicado == PRICE_OPEN)
      return open[i];
   if(InpPrecoAplicado == PRICE_HIGH)
      return high[i];
   if(InpPrecoAplicado == PRICE_LOW)
      return low[i];
   if(InpPrecoAplicado == PRICE_MEDIAN)
      return (high[i] + low[i]) / 2.0;
   if(InpPrecoAplicado == PRICE_TYPICAL)
      return (high[i] + low[i] + close[i]) / 3.0;
   if(InpPrecoAplicado == PRICE_WEIGHTED)
      return (high[i] + low[i] + 2.0 * close[i]) / 4.0;
   return close[i];
}

