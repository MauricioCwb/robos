//+------------------------------------------------------------------+
//|                                                 surfista_001.mq5 |
//|        Expert Advisor: cruzamento de duas medias Tillson T3 M5  |
//+------------------------------------------------------------------+
#property strict
#property version   "1.01"
#property description "EA para MT5 baseado no cruzamento de duas medias Tillson T3 no M5."

#include <Trade/Trade.mqh>

input group "Sinal Tillson T3"
input int                InpPeriodoRapido          = 3;
input double             InpFatorRapido            = 0.50;
input int                InpPeriodoLento           = 5;
input double             InpFatorLento             = 0.50;
input ENUM_APPLIED_PRICE InpPrecoAplicado          = PRICE_CLOSE;

input group "Execucao"
input bool               InpExecutarOrdens         = false;
input double             InpLote                   = 0.01;
input ulong              InpMagicNumber            = 530070;
input int                InpDesvioMaximoPontos     = 20;
input double             InpSpreadMaximoPontos     = 0.0;
input bool               InpInverterNoCruzamento   = true;

input group "Protecao (em pontos do MT5)"
input double             InpStopLossPontos         = 300.0;
input double             InpTakeProfitPontos       = 600.0;
input double             InpTrailingStopPontos     = 0.0;
input double             InpPassoTrailingPontos    = 50.0;

input group "Horario do servidor da corretora"
input bool               InpUsarFiltroHorario      = false;
input int                InpHoraInicio             = 0;
input int                InpMinutoInicio           = 0;
input int                InpHoraFim                = 23;
input int                InpMinutoFim              = 59;
input bool               InpFecharForaDoHorario    = false;

const ENUM_TIMEFRAMES TIMEFRAME_SINAL = PERIOD_M5;
const int             BARRAS_MINIMAS  = 200;

CTrade   trade;
datetime ultimaBarraM5 = 0;
string   ultimoEstado  = "Inicializando";

//+------------------------------------------------------------------+
//| Inicializacao                                                    |
//+------------------------------------------------------------------+
int OnInit()
{
   if(InpPeriodoRapido < 1 || InpPeriodoLento < 1 ||
      InpPeriodoRapido >= InpPeriodoLento)
   {
      Print("Parametros invalidos: use periodos positivos e o rapido menor que o lento.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpFatorRapido < 0.0 || InpFatorRapido > 1.0 ||
      InpFatorLento < 0.0 || InpFatorLento > 1.0)
   {
      Print("Parametros invalidos: os fatores T3 devem ficar entre 0 e 1.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(InpLote <= 0.0 || InpStopLossPontos < 0.0 ||
      InpTakeProfitPontos < 0.0 || InpTrailingStopPontos < 0.0 ||
      InpPassoTrailingPontos < 0.0)
   {
      Print("Parametros invalidos de lote ou protecao.");
      return INIT_PARAMETERS_INCORRECT;
   }

   if(!HorarioValido(InpHoraInicio, InpMinutoInicio) ||
      !HorarioValido(InpHoraFim, InpMinutoFim))
   {
      Print("Horario invalido. Use horas de 0 a 23 e minutos de 0 a 59.");
      return INIT_PARAMETERS_INCORRECT;
   }

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints((ulong)MathMax(InpDesvioMaximoPontos, 0));
   trade.SetTypeFillingBySymbol(_Symbol);
   trade.SetAsyncMode(false);

   // Impede uma entrada retroativa ao anexar o EA. O primeiro sinal sera
   // avaliado somente quando uma nova vela M5 comecar.
   ultimaBarraM5 = iTime(_Symbol, TIMEFRAME_SINAL, 0);

   if(_Period != TIMEFRAME_SINAL)
      Print("Aviso: o EA esta em outro grafico, mas os sinais continuam fixos no M5.");

   AtualizarPainel(0.0, 0.0, "Aguardando nova vela M5");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Finalizacao                                                      |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Comment("");
}

//+------------------------------------------------------------------+
//| Processamento principal                                          |
//+------------------------------------------------------------------+
void OnTick()
{
   GerenciarTrailingStop();

   if(!EhNovaBarraM5())
      return;

   double t3RapidaAtual = 0.0;
   double t3RapidaAnterior = 0.0;
   double t3LentaAtual = 0.0;
   double t3LentaAnterior = 0.0;

   if(!ObterDuasUltimasT3(InpPeriodoRapido, InpFatorRapido,
                          t3RapidaAtual, t3RapidaAnterior) ||
      !ObterDuasUltimasT3(InpPeriodoLento, InpFatorLento,
                          t3LentaAtual, t3LentaAnterior))
   {
      ultimoEstado = "Historico M5 ainda insuficiente";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   bool cruzouParaCima = (t3RapidaAnterior <= t3LentaAnterior &&
                          t3RapidaAtual > t3LentaAtual);
   bool cruzouParaBaixo = (t3RapidaAnterior >= t3LentaAnterior &&
                           t3RapidaAtual < t3LentaAtual);

   string estadoSinal = "Sem novo cruzamento";
   if(cruzouParaCima)
      estadoSinal = "Cruzamento de COMPRA";
   else if(cruzouParaBaixo)
      estadoSinal = "Cruzamento de VENDA";

   if(!InpExecutarOrdens)
   {
      ultimoEstado = estadoSinal + " | ordens desligadas";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(!EstaNoHorarioDeOperacao())
   {
      if(InpFecharForaDoHorario)
         FecharPosicoesDoEA();

      ultimoEstado = "Fora do horario de operacao";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(ExistePosicaoEstranhaNoSimbolo())
   {
      ultimoEstado = "Bloqueado: existe posicao de outro magic neste ativo";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(!SpreadPermitido())
   {
      ultimoEstado = "Sinal ignorado: spread acima do limite";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(cruzouParaCima)
      ProcessarSinal(POSITION_TYPE_BUY);
   else if(cruzouParaBaixo)
      ProcessarSinal(POSITION_TYPE_SELL);
   else
      ultimoEstado = estadoSinal;

   AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
}

//+------------------------------------------------------------------+
//| Detecta a abertura de uma nova vela M5                            |
//+------------------------------------------------------------------+
bool EhNovaBarraM5()
{
   datetime barraAtual = iTime(_Symbol, TIMEFRAME_SINAL, 0);

   if(barraAtual <= 0 || barraAtual == ultimaBarraM5)
      return false;

   ultimaBarraM5 = barraAtual;
   return true;
}

//+------------------------------------------------------------------+
//| Le os precos e calcula T3 das duas ultimas velas fechadas         |
//+------------------------------------------------------------------+
bool ObterDuasUltimasT3(const int periodo,
                        const double fator,
                        double &valorAtual,
                        double &valorAnterior)
{
   int quantidade = MathMax(BARRAS_MINIMAS, periodo * 12);
   double precos[];
   ArrayResize(precos, quantidade);

   int copiados = CopiarPrecosAplicados(quantidade, precos);
   if(copiados < MathMax(periodo * 6 + 3, 20))
      return false;

   ArrayResize(precos, copiados);

   double t3[];
   ArrayResize(t3, copiados);
   CalcularSerieT3(precos, copiados, periodo, fator, t3);

   // Copy* grava a barra mais antiga no indice zero. A ultima e a vela
   // em formacao; por isso usamos copiados-2 e copiados-3.
   valorAtual = t3[copiados - 2];
   valorAnterior = t3[copiados - 3];
   return (MathIsValidNumber(valorAtual) && MathIsValidNumber(valorAnterior));
}

//+------------------------------------------------------------------+
//| Copia o tipo de preco escolhido pelo usuario                      |
//+------------------------------------------------------------------+
int CopiarPrecosAplicados(const int quantidade, double &precos[])
{
   if(InpPrecoAplicado == PRICE_CLOSE)
      return CopyClose(_Symbol, TIMEFRAME_SINAL, 0, quantidade, precos);
   if(InpPrecoAplicado == PRICE_OPEN)
      return CopyOpen(_Symbol, TIMEFRAME_SINAL, 0, quantidade, precos);
   if(InpPrecoAplicado == PRICE_HIGH)
      return CopyHigh(_Symbol, TIMEFRAME_SINAL, 0, quantidade, precos);
   if(InpPrecoAplicado == PRICE_LOW)
      return CopyLow(_Symbol, TIMEFRAME_SINAL, 0, quantidade, precos);

   MqlRates taxas[];
   ArrayResize(taxas, quantidade);
   int copiados = CopyRates(_Symbol, TIMEFRAME_SINAL, 0, quantidade, taxas);
   if(copiados <= 0)
      return copiados;

   for(int i = 0; i < copiados; i++)
   {
      if(InpPrecoAplicado == PRICE_MEDIAN)
         precos[i] = (taxas[i].high + taxas[i].low) / 2.0;
      else if(InpPrecoAplicado == PRICE_TYPICAL)
         precos[i] = (taxas[i].high + taxas[i].low + taxas[i].close) / 3.0;
      else if(InpPrecoAplicado == PRICE_WEIGHTED)
         precos[i] = (taxas[i].high + taxas[i].low + 2.0 * taxas[i].close) / 4.0;
      else
         precos[i] = taxas[i].close;
   }

   return copiados;
}

//+------------------------------------------------------------------+
//| Calcula Tillson T3: seis EMAs em cascata                          |
//+------------------------------------------------------------------+
void CalcularSerieT3(const double &precos[],
                     const int total,
                     const int periodo,
                     const double fator,
                     double &saida[])
{
   double alfa = 2.0 / (periodo + 1.0);
   double e1 = precos[0];
   double e2 = precos[0];
   double e3 = precos[0];
   double e4 = precos[0];
   double e5 = precos[0];
   double e6 = precos[0];

   double b2 = fator * fator;
   double b3 = b2 * fator;
   double c1 = -b3;
   double c2 = 3.0 * b2 + 3.0 * b3;
   double c3 = -6.0 * b2 - 3.0 * fator - 3.0 * b3;
   double c4 = 1.0 + 3.0 * fator + 3.0 * b2 + b3;

   for(int i = 0; i < total; i++)
   {
      if(i > 0)
      {
         e1 += alfa * (precos[i] - e1);
         e2 += alfa * (e1 - e2);
         e3 += alfa * (e2 - e3);
         e4 += alfa * (e3 - e4);
         e5 += alfa * (e4 - e5);
         e6 += alfa * (e5 - e6);
      }

      saida[i] = c1 * e6 + c2 * e5 + c3 * e4 + c4 * e3;
   }
}

//+------------------------------------------------------------------+
//| Executa compra/venda e, se habilitado, inverte a posicao          |
//+------------------------------------------------------------------+
void ProcessarSinal(const ENUM_POSITION_TYPE tipoDesejado)
{
   if(ExistePosicaoDoEA(tipoDesejado))
   {
      ultimoEstado = "Sinal ja corresponde a posicao aberta";
      return;
   }

   ENUM_POSITION_TYPE tipoContrario = (tipoDesejado == POSITION_TYPE_BUY
                                       ? POSITION_TYPE_SELL
                                       : POSITION_TYPE_BUY);

   if(ExistePosicaoDoEA(tipoContrario))
   {
      if(!InpInverterNoCruzamento)
      {
         ultimoEstado = "Sinal contrario ignorado: inversao desligada";
         return;
      }

      if(!FecharPosicoesDoEA())
      {
         ultimoEstado = "Falha ao fechar a posicao contraria";
         return;
      }
   }

   AbrirPosicao(tipoDesejado);
}

//+------------------------------------------------------------------+
//| Abre uma ordem a mercado                                         |
//+------------------------------------------------------------------+
bool AbrirPosicao(const ENUM_POSITION_TYPE tipo)
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
   {
      ultimoEstado = "Falha ao obter cotacao";
      return false;
   }

   double volume = AjustarVolume(InpLote);
   double distanciaMinima = DistanciaMinimaStops();
   double distanciaSL = (InpStopLossPontos > 0.0
                         ? MathMax(InpStopLossPontos * _Point, distanciaMinima)
                         : 0.0);
   double distanciaTP = (InpTakeProfitPontos > 0.0
                         ? MathMax(InpTakeProfitPontos * _Point, distanciaMinima)
                         : 0.0);
   double sl = 0.0;
   double tp = 0.0;
   bool enviado = false;

   if(tipo == POSITION_TYPE_BUY)
   {
      if(distanciaSL > 0.0)
         sl = NormalizarPreco(tick.ask - distanciaSL);
      if(distanciaTP > 0.0)
         tp = NormalizarPreco(tick.ask + distanciaTP);

      enviado = trade.Buy(volume, _Symbol, 0.0, sl, tp, "Tilson T3 M5 compra");
   }
   else
   {
      if(distanciaSL > 0.0)
         sl = NormalizarPreco(tick.bid + distanciaSL);
      if(distanciaTP > 0.0)
         tp = NormalizarPreco(tick.bid - distanciaTP);

      enviado = trade.Sell(volume, _Symbol, 0.0, sl, tp, "Tilson T3 M5 venda");
   }

   if(!enviado || !ResultadoTradeBemSucedido())
   {
      ultimoEstado = "Falha na ordem: " + trade.ResultRetcodeDescription();
      Print(ultimoEstado, " | retcode=", trade.ResultRetcode());
      return false;
   }

   ultimoEstado = (tipo == POSITION_TYPE_BUY ? "Compra executada" : "Venda executada");
   return true;
}

//+------------------------------------------------------------------+
//| Fecha apenas as posicoes deste EA no simbolo atual                |
//+------------------------------------------------------------------+
bool FecharPosicoesDoEA()
{
   bool sucesso = true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      if(!trade.PositionClose(ticket) || !ResultadoTradeBemSucedido())
      {
         sucesso = false;
         Print("Falha ao fechar posicao ", ticket, ": ",
               trade.ResultRetcodeDescription());
      }
   }

   return sucesso;
}

//+------------------------------------------------------------------+
//| Trailing stop opcional, processado a cada tick                    |
//+------------------------------------------------------------------+
void GerenciarTrailingStop()
{
   if(!InpExecutarOrdens || InpTrailingStopPontos <= 0.0)
      return;

   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return;

   double distancia = MathMax(InpTrailingStopPontos * _Point,
                              DistanciaMinimaStops());
   double passo = InpPassoTrailingPontos * _Point;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      ENUM_POSITION_TYPE tipo = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double abertura = PositionGetDouble(POSITION_PRICE_OPEN);
      double slAtual = PositionGetDouble(POSITION_SL);
      double tpAtual = PositionGetDouble(POSITION_TP);
      double novoSL = 0.0;

      if(tipo == POSITION_TYPE_BUY)
      {
         if(tick.bid - abertura < distancia)
            continue;

         novoSL = NormalizarPreco(tick.bid - distancia);
         if(slAtual > 0.0 && novoSL <= slAtual + passo)
            continue;
      }
      else
      {
         if(abertura - tick.ask < distancia)
            continue;

         novoSL = NormalizarPreco(tick.ask + distancia);
         if(slAtual > 0.0 && novoSL >= slAtual - passo)
            continue;
      }

      if(!trade.PositionModify(ticket, novoSL, tpAtual) ||
         !ResultadoTradeBemSucedido())
      {
         Print("Falha ao atualizar trailing da posicao ", ticket, ": ",
               trade.ResultRetcodeDescription());
      }
   }
}

//+------------------------------------------------------------------+
//| Consultas de posicao                                             |
//+------------------------------------------------------------------+
bool ExistePosicaoDoEA(const ENUM_POSITION_TYPE tipo)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber &&
         (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == tipo)
         return true;
   }

   return false;
}

bool ExistePosicaoEstranhaNoSimbolo()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Filtros                                                          |
//+------------------------------------------------------------------+
bool SpreadPermitido()
{
   if(InpSpreadMaximoPontos <= 0.0)
      return true;

   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return false;

   double spreadPontos = (tick.ask - tick.bid) / _Point;
   return (spreadPontos <= InpSpreadMaximoPontos);
}

bool EstaNoHorarioDeOperacao()
{
   if(!InpUsarFiltroHorario)
      return true;

   MqlDateTime agora;
   TimeToStruct(TimeCurrent(), agora);
   int minutoAtual = agora.hour * 60 + agora.min;
   int inicio = InpHoraInicio * 60 + InpMinutoInicio;
   int fim = InpHoraFim * 60 + InpMinutoFim;

   if(inicio <= fim)
      return (minutoAtual >= inicio && minutoAtual <= fim);

   // Sessao que atravessa a meia-noite.
   return (minutoAtual >= inicio || minutoAtual <= fim);
}

bool HorarioValido(const int hora, const int minuto)
{
   return (hora >= 0 && hora <= 23 && minuto >= 0 && minuto <= 59);
}

//+------------------------------------------------------------------+
//| Normalizacoes para as regras do ativo                            |
//+------------------------------------------------------------------+
double AjustarVolume(const double solicitado)
{
   double minimo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maximo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double passo = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(passo <= 0.0)
      passo = minimo;

   double volume = MathMax(minimo, MathMin(maximo, solicitado));
   volume = minimo + MathFloor((volume - minimo + 1e-12) / passo) * passo;

   int digitosVolume = 0;
   double teste = passo;
   while(digitosVolume < 8 && MathAbs(teste - MathRound(teste)) > 1e-9)
   {
      teste *= 10.0;
      digitosVolume++;
   }

   return NormalizeDouble(volume, digitosVolume);
}

double NormalizarPreco(const double preco)
{
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0.0)
      tickSize = _Point;

   return NormalizeDouble(MathRound(preco / tickSize) * tickSize, _Digits);
}

double DistanciaMinimaStops()
{
   long nivelStops = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   return MathMax((double)nivelStops * _Point, _Point);
}

bool ResultadoTradeBemSucedido()
{
   uint codigo = trade.ResultRetcode();
   return (codigo == TRADE_RETCODE_DONE ||
           codigo == TRADE_RETCODE_DONE_PARTIAL ||
           codigo == TRADE_RETCODE_PLACED ||
           codigo == TRADE_RETCODE_NO_CHANGES);
}

//+------------------------------------------------------------------+
//| Painel simples no grafico                                        |
//+------------------------------------------------------------------+
void AtualizarPainel(const double t3Rapida,
                     const double t3Lenta,
                     const string estado)
{
   string posicao = "nenhuma";
   if(ExistePosicaoDoEA(POSITION_TYPE_BUY))
      posicao = "comprada";
   else if(ExistePosicaoDoEA(POSITION_TYPE_SELL))
      posicao = "vendida";

   Comment("Surfista 001 - Tillson T3 M5\n",
           "T3 rapida (", InpPeriodoRapido, "): ",
           DoubleToString(t3Rapida, _Digits), "\n",
           "T3 lenta (", InpPeriodoLento, "): ",
           DoubleToString(t3Lenta, _Digits), "\n",
           "Fatores rapida/lenta: ", DoubleToString(InpFatorRapido, 2),
           " / ", DoubleToString(InpFatorLento, 2), "\n",
           "Posicao: ", posicao, "\n",
           "Estado: ", estado, "\n",
           "Ordens: ", (InpExecutarOrdens ? "LIGADAS" : "DESLIGADAS"));
}
