//+------------------------------------------------------------------+
//|                                               Cruzamento9x20.mq5 |
//|                    Robo MT5 - cruzamento de medias moveis 9 e 20 |
//+------------------------------------------------------------------+
#property strict
#property version   "1.00"
#property description "Expert Advisor de exemplo para cruzamento das medias 9 e 20."

#include <Trade/Trade.mqh>

input bool               InpExecutarOrdens     = false;
input double             InpLote               = 100.0;
input double             InpParadaPontos       = 100.0;
input string             InpHorarioFechamento  = "18:20";

const int                PeriodoMediaRapida = 9;
const int                PeriodoMediaLenta  = 20;
const ENUM_MA_METHOD     TipoMediaRapida    = MODE_EMA;
const ENUM_MA_METHOD     TipoMediaLenta     = MODE_SMA;
const ENUM_APPLIED_PRICE PrecoMedia         = PRICE_CLOSE;
const bool               MostrarMedias      = true;
const bool               LinhaPrecoBranca   = true;
const bool               UsarCandleFechado  = true;
const bool               EntrarAoIniciar    = false;
const bool               UmaOperacaoPorCandle = true;
const double             DistanciaMinimaPontos = 62.0;
const double             StopMaximoPontos   = 0.0;
const bool               EncerrarNoFechamento = true;
const int                StopLossPontos     = 0;
const int                TakeProfitPontos   = 0;
const ulong              MagicNumber        = 920;

CTrade trade;

struct ResultadoDiario
{
   int    data;
   double lucro;
   double prejuizo;
   double total;
   int    operacoes;
};

int      handleMediaRapida = INVALID_HANDLE;
int      handleMediaLenta  = INVALID_HANDLE;
int      handleIndicadorVisual = INVALID_HANDLE;
datetime ultimaBarra       = 0;
bool     bloqueadoPorParadaPontos = false;
bool     bloqueadoPorStopPontos   = false;
bool     aguardandoPrimeiroCruzamento = true;
int      sinalBloqueadoPorParada  = 0;
int      sinalBloqueadoPorStop    = 0;
int      ultimoSinalOperado       = 0;
datetime ultimaBarraOperada       = 0;
double   resultadoPontosAcumulado = 0.0;
double   lucroEstimadoAcumulado   = 0.0;
double   prejuizoEstimadoAcumulado = 0.0;
double   resultadoEstimadoAcumulado = 0.0;
int      operacoesFechadas        = 0;
ResultadoDiario resultadosDiarios[];

//+------------------------------------------------------------------+
//| Inicializacao                                                     |
//+------------------------------------------------------------------+
int OnInit()
{
   if(PeriodoMediaRapida <= 0 || PeriodoMediaLenta <= 0)
   {
      Print("Periodos das medias devem ser maiores que zero.");
      return INIT_PARAMETERS_INCORRECT;
   }

   handleMediaRapida = iMA(_Symbol, _Period, PeriodoMediaRapida, 0, TipoMediaRapida, PrecoMedia);
   handleMediaLenta  = iMA(_Symbol, _Period, PeriodoMediaLenta, 0, TipoMediaLenta, PrecoMedia);

   if(handleMediaRapida == INVALID_HANDLE || handleMediaLenta == INVALID_HANDLE)
   {
      Print("Falha ao criar handles das medias. Erro: ", GetLastError());
      return INIT_FAILED;
   }

   if(MostrarMedias)
   {
      handleIndicadorVisual = iCustom(_Symbol, _Period, "Cruzamento9x20_Indicador",
                                      PeriodoMediaRapida, PeriodoMediaLenta, PrecoMedia);

      if(handleIndicadorVisual != INVALID_HANDLE)
         ChartIndicatorAdd(0, 0, handleIndicadorVisual);
      else
         Print("Indicador visual nao encontrado. Compile Cruzamento9x20_Indicador.mq5 em MQL5\\Indicators.");
   }

   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetTypeFillingBySymbol(_Symbol);

   if(LinhaPrecoBranca)
      ConfigurarLinhaPrecoBranca();

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Finalizacao                                                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   RegistrarPosicoesAbertasNoRelatorio();
   EmitirRelatorioFinal();

   if(handleMediaRapida != INVALID_HANDLE)
      IndicatorRelease(handleMediaRapida);

   if(handleMediaLenta != INVALID_HANDLE)
      IndicatorRelease(handleMediaLenta);

   if(handleIndicadorVisual != INVALID_HANDLE)
      IndicatorRelease(handleIndicadorVisual);

   Comment("");
}

//+------------------------------------------------------------------+
//| Tick principal                                                    |
//+------------------------------------------------------------------+
void OnTick()
{
   if(UsarCandleFechado && !EhNovaBarra())
      return;

   double mediaRapida[];
   double mediaLenta[];

   ArrayResize(mediaRapida, 3);
   ArrayResize(mediaLenta, 3);
   ArraySetAsSeries(mediaRapida, true);
   ArraySetAsSeries(mediaLenta, true);

   if(CopyBuffer(handleMediaRapida, 0, 0, 3, mediaRapida) != 3 ||
      CopyBuffer(handleMediaLenta, 0, 0, 3, mediaLenta) != 3)
   {
      Print("Ainda nao foi possivel ler os buffers das medias. Erro: ", GetLastError());
      return;
   }

   int indiceAtual    = (UsarCandleFechado ? 1 : 0);
   int indiceAnterior = indiceAtual + 1;

   double rapidaAtual    = mediaRapida[indiceAtual];
   double rapidaAnterior = mediaRapida[indiceAnterior];
   double lentaAtual     = mediaLenta[indiceAtual];
   double lentaAnterior  = mediaLenta[indiceAnterior];

   bool cruzouParaCima  = (rapidaAnterior <= lentaAnterior && rapidaAtual > lentaAtual);
   bool cruzouParaBaixo = (rapidaAnterior >= lentaAnterior && rapidaAtual < lentaAtual);
   bool rapidaAcima     = (rapidaAtual > lentaAtual);
   bool rapidaAbaixo    = (rapidaAtual < lentaAtual);
   double distanciaMedias = MathAbs(rapidaAtual - lentaAtual);
   bool distanciaOk     = (distanciaMedias >= DistanciaMinimaPontos);
   int sinalAtual        = ((distanciaOk && rapidaAcima) ? 1 : ((distanciaOk && rapidaAbaixo) ? -1 : 0));
   double volumeEfetivo = AjustarVolume(InpLote);

   Comment(
      "Cruzamento 9x20\n",
      "Media rapida: ", DoubleToString(rapidaAtual, _Digits), "\n",
      "Media lenta:  ", DoubleToString(lentaAtual, _Digits), "\n",
      "Base: ", (UsarCandleFechado ? "candle fechado" : "candle atual"), "\n",
      "Estado: ", (sinalAtual == 1 ? "comprado" : (sinalAtual == -1 ? "vendido" : "neutro")), "\n",
      "Distancia medias: ", DoubleToString(distanciaMedias, 1), "\n",
      "Volume: ", DoubleToString(volumeEfetivo, 2), "\n",
      "Parada: ", (bloqueadoPorParadaPontos ? "aguardando cruzamento" : "liberada"), "\n",
      "Stop: ", (bloqueadoPorStopPontos ? "aguardando cruzamento" : "liberado"), "\n",
      "Resultado pontos: ", DoubleToString(resultadoPontosAcumulado, 1), "\n",
      "Lucro estimado: ", DoubleToString(lucroEstimadoAcumulado, 2), "\n",
      "Prejuizo estimado: ", DoubleToString(prejuizoEstimadoAcumulado, 2), "\n",
      "Liquido estimado: ", DoubleToString(resultadoEstimadoAcumulado, 2), "\n",
      "Operacoes fechadas: ", IntegerToString(operacoesFechadas), "\n",
      "Primeira entrada: ", (aguardandoPrimeiroCruzamento ? "aguardando cruzamento" : "liberada"), "\n",
      "Filtro candle: ", (UmaOperacaoPorCandle ? "ligado" : "desligado"), "\n",
      "Ordens: ", (InpExecutarOrdens ? "ligadas" : "desligadas")
   );

   if(cruzouParaCima)
   {
   }
   else if(cruzouParaBaixo)
   {
   }

   if(!InpExecutarOrdens)
      return;

   if(EncerrarNoFechamento && EhHorarioDeFechamento())
   {
      FecharTodasPosicoesEA();
      return;
   }

   if(VerificarParadaPorPontos())
      return;

   if(VerificarStopMaximoPorPontos())
      return;

   if(bloqueadoPorParadaPontos)
   {
      if(sinalAtual != 0 && sinalAtual != sinalBloqueadoPorParada)
      {
         bloqueadoPorParadaPontos = false;
         sinalBloqueadoPorParada = 0;
      }
      else
         return;
   }

   if(bloqueadoPorStopPontos)
   {
      if(sinalAtual != 0 && sinalAtual != sinalBloqueadoPorStop)
      {
         bloqueadoPorStopPontos = false;
         sinalBloqueadoPorStop = 0;
      }
      else
         return;
   }

   if(sinalAtual == 0)
      return;

   if(aguardandoPrimeiroCruzamento && !EntrarAoIniciar)
   {
      if((cruzouParaCima && sinalAtual == 1) || (cruzouParaBaixo && sinalAtual == -1))
         aguardandoPrimeiroCruzamento = false;
      else
         return;
   }
   else if(EntrarAoIniciar)
   {
      aguardandoPrimeiroCruzamento = false;
   }

   if(!PodeOperarSinal(sinalAtual))
      return;

   bool operou = false;

   if(sinalAtual == 1)
      operou = EntrarComprado();
   else if(sinalAtual == -1)
      operou = EntrarVendido();

   if(operou)
      RegistrarSinalOperado(sinalAtual);
}

//+------------------------------------------------------------------+
//| Retorna verdadeiro somente na abertura de uma nova barra          |
//+------------------------------------------------------------------+
bool EhNovaBarra()
{
   datetime tempoBarraAtual = iTime(_Symbol, _Period, 0);

   if(tempoBarraAtual == 0)
      return false;

   if(tempoBarraAtual == ultimaBarra)
      return false;

   ultimaBarra = tempoBarraAtual;
   return true;
}

//+------------------------------------------------------------------+
//| Configura linhas de preco do grafico em branco                    |
//+------------------------------------------------------------------+
void ConfigurarLinhaPrecoBranca()
{
   ChartSetInteger(0, CHART_COLOR_BID, clrWhite);
   ChartSetInteger(0, CHART_COLOR_ASK, clrWhite);
   ChartSetInteger(0, CHART_COLOR_LAST, clrWhite);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Evita multiplas inversoes dentro do mesmo candle                  |
//+------------------------------------------------------------------+
bool PodeOperarSinal(const int sinalAtual)
{
   datetime barraAtual = iTime(_Symbol, _Period, 0);

   if(sinalAtual == 1 && ExistePosicao(POSITION_TYPE_BUY))
      return false;

   if(sinalAtual == -1 && ExistePosicao(POSITION_TYPE_SELL))
      return false;

   if(!UmaOperacaoPorCandle)
      return true;

   if(ultimoSinalOperado == 0)
      return true;

   if(barraAtual == ultimaBarraOperada)
      return false;

   return true;
}

//+------------------------------------------------------------------+
//| Registra o ultimo sinal operado                                   |
//+------------------------------------------------------------------+
void RegistrarSinalOperado(const int sinalAtual)
{
   ultimoSinalOperado = sinalAtual;
   ultimaBarraOperada = iTime(_Symbol, _Period, 0);
}

//+------------------------------------------------------------------+
//| Entrada comprada                                                  |
//+------------------------------------------------------------------+
bool EntrarComprado()
{
   if(ExistePosicao(POSITION_TYPE_BUY))
      return true;

   if(!FecharPosicoes(POSITION_TYPE_SELL))
      return false;

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double volume = AjustarVolume(InpLote);
   double sl = 0.0;
   double tp = 0.0;

   if(StopLossPontos > 0)
      sl = NormalizeDouble(ask - StopLossPontos * _Point, _Digits);

   if(TakeProfitPontos > 0)
      tp = NormalizeDouble(ask + TakeProfitPontos * _Point, _Digits);

   if(!trade.Buy(volume, _Symbol, ask, sl, tp, "Cruzamento 9x20 compra"))
   {
      Print("Falha ao comprar. Retcode: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Entrada vendida                                                   |
//+------------------------------------------------------------------+
bool EntrarVendido()
{
   if(ExistePosicao(POSITION_TYPE_SELL))
      return true;

   if(!FecharPosicoes(POSITION_TYPE_BUY))
      return false;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double volume = AjustarVolume(InpLote);
   double sl = 0.0;
   double tp = 0.0;

   if(StopLossPontos > 0)
      sl = NormalizeDouble(bid + StopLossPontos * _Point, _Digits);

   if(TakeProfitPontos > 0)
      tp = NormalizeDouble(bid - TakeProfitPontos * _Point, _Digits);

   if(!trade.Sell(volume, _Symbol, bid, sl, tp, "Cruzamento 9x20 venda"))
   {
      Print("Falha ao vender. Retcode: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Verifica posicao do EA no simbolo atual                           |
//+------------------------------------------------------------------+
bool ExistePosicao(const ENUM_POSITION_TYPE tipo)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == tipo)
         return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Fecha posicoes do EA no simbolo atual                             |
//+------------------------------------------------------------------+
bool FecharPosicoes(const ENUM_POSITION_TYPE tipo)
{
   bool sucesso = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) != tipo)
         continue;

      RegistrarResultadoPontos();

      if(!trade.PositionClose(ticket))
      {
         sucesso = false;
         Print("Falha ao fechar posicao ", ticket, ". Retcode: ",
               trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
      }
   }

   return sucesso;
}

//+------------------------------------------------------------------+
//| Fecha todas as posicoes do EA no simbolo atual                    |
//+------------------------------------------------------------------+
bool FecharTodasPosicoesEA()
{
   bool sucesso = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      RegistrarResultadoPontos();

      if(!trade.PositionClose(ticket))
      {
         sucesso = false;
         Print("Falha ao fechar posicao ", ticket, ". Retcode: ",
               trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
      }
   }

   return sucesso;
}

//+------------------------------------------------------------------+
//| Registra resultado em pontos antes de fechar uma posicao          |
//+------------------------------------------------------------------+
void RegistrarResultadoPontos()
{
   ENUM_POSITION_TYPE tipo = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
   double precoEntrada = PositionGetDouble(POSITION_PRICE_OPEN);
   double precoSaida = 0.0;
   double pontos = 0.0;

   if(tipo == POSITION_TYPE_BUY)
   {
      precoSaida = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      pontos = precoSaida - precoEntrada;
   }
   else if(tipo == POSITION_TYPE_SELL)
   {
      precoSaida = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      pontos = precoEntrada - precoSaida;
   }
   else
   {
      return;
   }

   resultadoPontosAcumulado += pontos;
   operacoesFechadas++;

   double valorEstimado = CalcularValorEstimado(pontos);

   if(valorEstimado >= 0.0)
      lucroEstimadoAcumulado += valorEstimado;
   else
      prejuizoEstimadoAcumulado += MathAbs(valorEstimado);

   resultadoEstimadoAcumulado += valorEstimado;

   RegistrarResultadoDiario(TimeCurrent(), valorEstimado);
}

//+------------------------------------------------------------------+
//| Registra posicoes que ainda estejam abertas no fim do teste       |
//+------------------------------------------------------------------+
void RegistrarPosicoesAbertasNoRelatorio()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      RegistrarResultadoPontos();
   }
}

//+------------------------------------------------------------------+
//| Acumula resultado financeiro estimado por dia                     |
//+------------------------------------------------------------------+
void RegistrarResultadoDiario(const datetime horario, const double valorEstimado)
{
   MqlDateTime dataHora;
   TimeToStruct(horario, dataHora);
   int chaveData = dataHora.year * 10000 + dataHora.mon * 100 + dataHora.day;
   int totalDias = ArraySize(resultadosDiarios);

   for(int i = 0; i < totalDias; i++)
   {
      if(resultadosDiarios[i].data == chaveData)
      {
         if(valorEstimado >= 0.0)
            resultadosDiarios[i].lucro += valorEstimado;
         else
            resultadosDiarios[i].prejuizo += MathAbs(valorEstimado);

         resultadosDiarios[i].total += valorEstimado;
         resultadosDiarios[i].operacoes++;
         return;
      }
   }

   ArrayResize(resultadosDiarios, totalDias + 1);
   resultadosDiarios[totalDias].data = chaveData;
   resultadosDiarios[totalDias].lucro = (valorEstimado >= 0.0 ? valorEstimado : 0.0);
   resultadosDiarios[totalDias].prejuizo = (valorEstimado < 0.0 ? MathAbs(valorEstimado) : 0.0);
   resultadosDiarios[totalDias].total = valorEstimado;
   resultadosDiarios[totalDias].operacoes = 1;
}

//+------------------------------------------------------------------+
//| Emite resumo final por dia e total geral                          |
//+------------------------------------------------------------------+
void EmitirRelatorioFinal()
{
   int totalDias = ArraySize(resultadosDiarios);

   if(totalDias <= 0)
   {
      Print("Relatorio final: nenhuma operacao fechada.");
      return;
   }

   OrdenarResultadosDiarios();

   double lucroGeral = 0.0;
   double prejuizoGeral = 0.0;
   double totalGeral = 0.0;
   int operacoesGeral = 0;

   Print("Relatorio final por dia");

   for(int i = 0; i < totalDias; i++)
   {
      lucroGeral += resultadosDiarios[i].lucro;
      prejuizoGeral += resultadosDiarios[i].prejuizo;
      totalGeral += resultadosDiarios[i].total;
      operacoesGeral += resultadosDiarios[i].operacoes;

      Print("Dia: ", FormatarData(resultadosDiarios[i].data),
            " | Lucro: ", DoubleToString(resultadosDiarios[i].lucro, 2),
            " | Prejuizo: ", DoubleToString(resultadosDiarios[i].prejuizo, 2),
            " | Total: ", DoubleToString(resultadosDiarios[i].total, 2),
            " | Operacoes: ", IntegerToString(resultadosDiarios[i].operacoes));
   }

   Print("Somatorio geral",
         " | Lucro: ", DoubleToString(lucroGeral, 2),
         " | Prejuizo: ", DoubleToString(prejuizoGeral, 2),
         " | Total: ", DoubleToString(totalGeral, 2),
         " | Operacoes: ", IntegerToString(operacoesGeral));
}

//+------------------------------------------------------------------+
//| Ordena resultados por data                                        |
//+------------------------------------------------------------------+
void OrdenarResultadosDiarios()
{
   int totalDias = ArraySize(resultadosDiarios);

   for(int i = 0; i < totalDias - 1; i++)
   {
      for(int j = i + 1; j < totalDias; j++)
      {
         if(resultadosDiarios[j].data < resultadosDiarios[i].data)
         {
            ResultadoDiario temp = resultadosDiarios[i];
            resultadosDiarios[i] = resultadosDiarios[j];
            resultadosDiarios[j] = temp;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Formata data AAAAMMDD para AAAA.MM.DD                             |
//+------------------------------------------------------------------+
string FormatarData(const int chaveData)
{
   int ano = chaveData / 10000;
   int mes = (chaveData / 100) % 100;
   int dia = chaveData % 100;

   return StringFormat("%04d.%02d.%02d", ano, mes, dia);
}

//+------------------------------------------------------------------+
//| Calcula valor financeiro estimado a partir dos pontos             |
//+------------------------------------------------------------------+
double CalcularValorEstimado(const double pontos)
{
   double tamanhoTick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double valorTick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double volume = AjustarVolume(InpLote);

   if(tamanhoTick <= 0.0 || valorTick <= 0.0)
      return 0.0;

   return (pontos / tamanhoTick) * valorTick * volume;
}

//+------------------------------------------------------------------+
//| Verifica parada por pontos e aguarda novo cruzamento              |
//+------------------------------------------------------------------+
bool VerificarParadaPorPontos()
{
   if(InpParadaPontos <= 0.0)
      return false;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      ENUM_POSITION_TYPE tipo = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double precoEntrada = PositionGetDouble(POSITION_PRICE_OPEN);
      double pontos = 0.0;

      if(tipo == POSITION_TYPE_BUY)
         pontos = bid - precoEntrada;
      else if(tipo == POSITION_TYPE_SELL)
         pontos = precoEntrada - ask;

      if(pontos >= InpParadaPontos)
      {
         if(FecharTodasPosicoesEA())
         {
            bloqueadoPorParadaPontos = true;
            sinalBloqueadoPorParada = (tipo == POSITION_TYPE_BUY ? 1 : -1);
         }

         return true;
      }
   }

   return false;
}

//+------------------------------------------------------------------+
//| Verifica stop maximo por pontos e aguarda novo cruzamento         |
//+------------------------------------------------------------------+
bool VerificarStopMaximoPorPontos()
{
   if(StopMaximoPontos <= 0.0)
      return false;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      ENUM_POSITION_TYPE tipo = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double precoEntrada = PositionGetDouble(POSITION_PRICE_OPEN);
      double pontos = 0.0;

      if(tipo == POSITION_TYPE_BUY)
         pontos = bid - precoEntrada;
      else if(tipo == POSITION_TYPE_SELL)
         pontos = precoEntrada - ask;

      if(pontos <= -StopMaximoPontos)
      {
         if(FecharTodasPosicoesEA())
         {
            bloqueadoPorStopPontos = true;
            sinalBloqueadoPorStop = (tipo == POSITION_TYPE_BUY ? 1 : -1);
         }

         return true;
      }
   }

   return false;
}

//+------------------------------------------------------------------+
//| Verifica horario configurado para fechamento                      |
//+------------------------------------------------------------------+
bool EhHorarioDeFechamento()
{
   if(StringLen(InpHorarioFechamento) < 5)
      return false;

   int hora = (int)StringToInteger(StringSubstr(InpHorarioFechamento, 0, 2));
   int minuto = (int)StringToInteger(StringSubstr(InpHorarioFechamento, 3, 2));

   if(hora < 0 || hora > 23 || minuto < 0 || minuto > 59)
      return false;

   MqlDateTime agora;
   TimeToStruct(TimeCurrent(), agora);

   int minutosAgora = agora.hour * 60 + agora.min;
   int minutosFechamento = hora * 60 + minuto;

   return (minutosAgora >= minutosFechamento);
}

//+------------------------------------------------------------------+
//| Ajusta volume para minimo, maximo e passo aceitos pelo ativo      |
//+------------------------------------------------------------------+
double AjustarVolume(const double volumeSolicitado)
{
   double volumeMinimo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double volumeMaximo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double volumePasso  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   if(volumePasso <= 0.0)
      volumePasso = 1.0;

   double volume = MathMax(volumeSolicitado, volumeMinimo);
   volume = MathMin(volume, volumeMaximo);
   volume = MathFloor(volume / volumePasso) * volumePasso;

   return NormalizeDouble(volume, 2);
}
