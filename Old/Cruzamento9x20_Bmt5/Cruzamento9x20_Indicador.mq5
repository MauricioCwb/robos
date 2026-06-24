//+------------------------------------------------------------------+
//|                                     Cruzamento9x20_Indicador.mq5 |
//|                         Medias 9 exponencial verde e 20 simples  |
//+------------------------------------------------------------------+
#property strict
#property indicator_chart_window
#property indicator_buffers 4
#property indicator_plots   3

#property indicator_label1  "Media 9 EMA"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrLime
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_label2  "Media 20 SMA"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

#property indicator_label3  "Estado Compra/Venda"
#property indicator_type3   DRAW_COLOR_LINE
#property indicator_color3  clrLime,clrRed
#property indicator_style3  STYLE_SOLID
#property indicator_width3  4

input int                InpPeriodoMediaRapida = 9;
input int                InpPeriodoMediaLenta  = 20;
input ENUM_APPLIED_PRICE InpPrecoMedia         = PRICE_CLOSE;

double bufferMediaRapida[];
double bufferMediaLenta[];
double bufferEstado[];
double bufferCorEstado[];

int handleMediaRapida = INVALID_HANDLE;
int handleMediaLenta  = INVALID_HANDLE;

//+------------------------------------------------------------------+
//| Inicializacao                                                     |
//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(0, bufferMediaRapida, INDICATOR_DATA);
   SetIndexBuffer(1, bufferMediaLenta, INDICATOR_DATA);
   SetIndexBuffer(2, bufferEstado, INDICATOR_DATA);
   SetIndexBuffer(3, bufferCorEstado, INDICATOR_COLOR_INDEX);

   PlotIndexSetInteger(0, PLOT_DRAW_BEGIN, InpPeriodoMediaRapida);
   PlotIndexSetInteger(1, PLOT_DRAW_BEGIN, InpPeriodoMediaLenta);
   PlotIndexSetInteger(2, PLOT_DRAW_BEGIN, InpPeriodoMediaLenta);

   handleMediaRapida = iMA(_Symbol, _Period, InpPeriodoMediaRapida, 0, MODE_EMA, InpPrecoMedia);
   handleMediaLenta  = iMA(_Symbol, _Period, InpPeriodoMediaLenta, 0, MODE_SMA, InpPrecoMedia);

   if(handleMediaRapida == INVALID_HANDLE || handleMediaLenta == INVALID_HANDLE)
   {
      Print("Falha ao criar handles das medias do indicador. Erro: ", GetLastError());
      return INIT_FAILED;
   }

   IndicatorSetString(INDICATOR_SHORTNAME, "Cruzamento 9 EMA / 20 SMA");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Finalizacao                                                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(handleMediaRapida != INVALID_HANDLE)
      IndicatorRelease(handleMediaRapida);

   if(handleMediaLenta != INVALID_HANDLE)
      IndicatorRelease(handleMediaLenta);
}

//+------------------------------------------------------------------+
//| Calculo                                                           |
//+------------------------------------------------------------------+
int OnCalculate(
   const int rates_total,
   const int prev_calculated,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   const long &tick_volume[],
   const long &volume[],
   const int &spread[]
)
{
   if(rates_total <= InpPeriodoMediaLenta)
      return 0;

   if(CopyBuffer(handleMediaRapida, 0, 0, rates_total, bufferMediaRapida) <= 0 ||
      CopyBuffer(handleMediaLenta, 0, 0, rates_total, bufferMediaLenta) <= 0)
   {
      Print("Falha ao copiar buffers do indicador. Erro: ", GetLastError());
      return prev_calculated;
   }

   for(int i = 0; i < rates_total; i++)
   {
      bufferEstado[i] = close[i];
      bufferCorEstado[i] = (bufferMediaRapida[i] >= bufferMediaLenta[i] ? 0 : 1);
   }

   return rates_total;
}
