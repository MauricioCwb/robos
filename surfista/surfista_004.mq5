//+------------------------------------------------------------------+
//|                                                 surfista_004.mq5 |
//|        Expert Advisor: cruzamento de duas medias Tillson T3 M5  |
//+------------------------------------------------------------------+
#property strict
#property version   "4.00"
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
const string          PREFIXO_SIMULACAO = "surfista_004_sim_";

CTrade   trade;
datetime ultimaBarraM5 = 0;
string   ultimoEstado  = "Inicializando";
int      handleCurvas  = INVALID_HANDLE;
double   ultimaT3Rapida = 0.0;
double   ultimaT3Lenta  = 0.0;
long     primeiraBarraVisivelAnterior = -1;
long     quantidadeVisivelAnterior = -1;
datetime barraAtualSimulacaoAnterior = 0;
bool     objetosSimulacaoPresentes = false;
int      entradasSimuladasVisiveis = 0;
int      saidasSimuladasVisiveis = 0;
double   ganhosSimuladosVisiveis = 0.0;
double   perdasSimuladasVisiveis = 0.0;
double   saldoSimuladoVisivel = 0.0;
int      saidasReais = 0;
double   ganhosReais = 0.0;
double   perdasReais = 0.0;
double   saldoReal = 0.0;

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

   if(_Period != TIMEFRAME_SINAL)
   {
      Print("O Surfista 004 deve ser colocado em um grafico M5 para desenhar as curvas corretamente.");
      return INIT_PARAMETERS_INCORRECT;
   }

   handleCurvas = iCustom(_Symbol, TIMEFRAME_SINAL, "surfista_003_curvas",
                          InpPeriodoRapido, InpFatorRapido,
                          InpPeriodoLento, InpFatorLento,
                          InpPrecoAplicado);
   if(handleCurvas == INVALID_HANDLE)
   {
      Print("Nao foi possivel carregar surfista_003_curvas. Erro: ", GetLastError());
      return INIT_FAILED;
   }

   if(!ChartIndicatorAdd(0, 0, handleCurvas))
   {
      Print("Nao foi possivel desenhar as curvas Tillson. Erro: ", GetLastError());
      IndicatorRelease(handleCurvas);
      handleCurvas = INVALID_HANDLE;
      return INIT_FAILED;
   }

   // Impede uma entrada retroativa ao anexar o EA. O primeiro sinal sera
   // avaliado somente quando uma nova vela M5 comecar.
   ultimaBarraM5 = iTime(_Symbol, TIMEFRAME_SINAL, 0);
   RecalcularTotaisReais();
   EventSetTimer(1);

   AtualizarPainel(0.0, 0.0, "Aguardando nova vela M5");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Finalizacao                                                      |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   RemoverObjetosSimulacao();

   if(handleCurvas != INVALID_HANDLE)
      IndicatorRelease(handleCurvas);

   Comment("");
}

//+------------------------------------------------------------------+
//| Processamento principal                                          |
//+------------------------------------------------------------------+
void OnTick()
{
   GerenciarTrailingStop();

   if(!EhNovaBarraM5())
   {
      AtualizarPainel(ultimaT3Rapida, ultimaT3Lenta, ultimoEstado);
      return;
   }

   double t3RapidaAtual = 0.0;
   double t3RapidaAnterior = 0.0;
   double t3LentaAtual = 0.0;
   double t3LentaAnterior = 0.0;

   if(!ObterValoresDasCurvas(t3RapidaAtual, t3RapidaAnterior,
                             t3LentaAtual, t3LentaAnterior))
   {
      ultimoEstado = "Curvas T3 ainda sem dados suficientes";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   ultimaT3Rapida = t3RapidaAtual;
   ultimaT3Lenta = t3LentaAtual;

   bool cruzouParaCima = (t3RapidaAnterior <= t3LentaAnterior &&
                          t3RapidaAtual > t3LentaAtual);
   bool cruzouParaBaixo = (t3RapidaAnterior >= t3LentaAnterior &&
                           t3RapidaAtual < t3LentaAtual);

   string estadoSinal = "Sem novo cruzamento";
   if(cruzouParaCima)
      estadoSinal = "Cruzamento de COMPRA";
   else if(cruzouParaBaixo)
      estadoSinal = "Cruzamento de VENDA";

   if(ModoSimulacaoAtivo())
   {
      AtualizarSimulacaoVisivel(true);
      ultimoEstado = "SIMULACAO VISUAL | " + estadoSinal;
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(objetosSimulacaoPresentes)
      RemoverObjetosSimulacao();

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
//| Atualiza a simulacao mesmo sem ticks e ao rolar/alterar o grafico |
//+------------------------------------------------------------------+
void OnTimer()
{
   if(ModoSimulacaoAtivo())
      AtualizarSimulacaoVisivel(false);
   else if(objetosSimulacaoPresentes)
      RemoverObjetosSimulacao();

   AtualizarPainel(ultimaT3Rapida, ultimaT3Lenta, ultimoEstado);
}

void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && ModoSimulacaoAtivo())
      AtualizarSimulacaoVisivel(true);
}

//+------------------------------------------------------------------+
//| Marca no grafico toda entrada e saida executada                   |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD || trans.deal == 0)
      return;

   if(!HistoryDealSelect(trans.deal))
      return;
   if(HistoryDealGetString(trans.deal, DEAL_SYMBOL) != _Symbol ||
      (ulong)HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagicNumber)
      return;

   ENUM_DEAL_ENTRY entrada = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   ENUM_DEAL_TYPE tipo = (ENUM_DEAL_TYPE)HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   ENUM_DEAL_REASON motivo = (ENUM_DEAL_REASON)HistoryDealGetInteger(trans.deal, DEAL_REASON);
   datetime horario = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);
   double preco = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   double resultadoLiquido = HistoryDealGetDouble(trans.deal, DEAL_PROFIT) +
                             HistoryDealGetDouble(trans.deal, DEAL_SWAP) +
                             HistoryDealGetDouble(trans.deal, DEAL_COMMISSION) +
                             HistoryDealGetDouble(trans.deal, DEAL_FEE);
   long idPosicao = HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   string rotulo;

   if(entrada == DEAL_ENTRY_IN)
      rotulo = (tipo == DEAL_TYPE_BUY ? "COMPRA" : "VENDA");
   else if(entrada == DEAL_ENTRY_INOUT)
      rotulo = "REVERSAO";
   else
   {
      rotulo = "SAIDA";
      if(motivo == DEAL_REASON_SL)
         rotulo = "SAIDA STOP";
      else if(motivo == DEAL_REASON_TP)
         rotulo = "SAIDA ALVO";

      resultadoLiquido = CalcularResultadoPosicaoReal(idPosicao);
   }

   CriarMarcadorNegociacao(trans.deal, horario, preco, tipo,
                           entrada, rotulo, resultadoLiquido);

   if(entrada == DEAL_ENTRY_OUT || entrada == DEAL_ENTRY_OUT_BY)
   {
      datetime horarioEntrada = 0;
      double precoEntrada = 0.0;

      if(ObterEntradaReal(idPosicao, horarioEntrada, precoEntrada))
         DesenharResultadoReal(trans.deal, horarioEntrada, precoEntrada,
                              horario, preco, resultadoLiquido);

      RegistrarResultadoReal(resultadoLiquido);
   }

   ultimoEstado = rotulo + " executada em " + DoubleToString(preco, _Digits);
   AtualizarPainel(ultimaT3Rapida, ultimaT3Lenta, ultimoEstado);
}

//+------------------------------------------------------------------+
//| Le os mesmos buffers que estao desenhados no grafico              |
//+------------------------------------------------------------------+
bool ObterValoresDasCurvas(double &rapidaAtual,
                           double &rapidaAnterior,
                           double &lentaAtual,
                           double &lentaAnterior)
{
   if(handleCurvas == INVALID_HANDLE || BarsCalculated(handleCurvas) < 3)
      return false;

   double rapida[2];
   double lenta[2];
   if(CopyBuffer(handleCurvas, 0, 1, 2, rapida) != 2 ||
      CopyBuffer(handleCurvas, 1, 1, 2, lenta) != 2)
      return false;

   // CopyBuffer grava primeiro a barra mais antiga: [0]=vela 2, [1]=vela 1.
   rapidaAnterior = rapida[0];
   rapidaAtual = rapida[1];
   lentaAnterior = lenta[0];
   lentaAtual = lenta[1];

   return (MathIsValidNumber(rapidaAtual) &&
           MathIsValidNumber(rapidaAnterior) &&
           MathIsValidNumber(lentaAtual) &&
           MathIsValidNumber(lentaAnterior) &&
           rapidaAtual != EMPTY_VALUE && rapidaAnterior != EMPTY_VALUE &&
           lentaAtual != EMPTY_VALUE && lentaAnterior != EMPTY_VALUE);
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

      enviado = trade.Buy(volume, _Symbol, 0.0, sl, tp, "Surfista 004 compra");
   }
   else
   {
      if(distanciaSL > 0.0)
         sl = NormalizarPreco(tick.bid + distanciaSL);
      if(distanciaTP > 0.0)
         tp = NormalizarPreco(tick.bid - distanciaTP);

      enviado = trade.Sell(volume, _Symbol, 0.0, sl, tp, "Surfista 004 venda");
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
   if(ModoSimulacaoAtivo() || InpTrailingStopPontos <= 0.0)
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
//| Converte um resultado para a moeda da conta                       |
//+------------------------------------------------------------------+
string FormatarValorMonetario(const double valor, const bool mostrarPositivo)
{
   string prefixo = "";
   if(valor < -0.0000001)
      prefixo = "-";
   else if(valor > 0.0000001 && mostrarPositivo)
      prefixo = "+";

   return prefixo + DoubleToString(MathAbs(valor), 2) + " " +
          AccountInfoString(ACCOUNT_CURRENCY);
}

//+------------------------------------------------------------------+
//| Estima o resultado financeiro da operacao simulada                |
//+------------------------------------------------------------------+
double CalcularResultadoSimulado(const int posicao,
                                 const double precoEntrada,
                                 const double precoSaida)
{
   double resultado = 0.0;
   ENUM_ORDER_TYPE tipo = (posicao == 1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double volume = AjustarVolume(InpLote);

   if(OrderCalcProfit(tipo, _Symbol, volume,
                      precoEntrada, precoSaida, resultado))
      return resultado;

   double tamanhoTick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double valorTick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   if(tamanhoTick <= 0.0 || valorTick <= 0.0)
      return 0.0;

   double movimento = (posicao == 1 ? precoSaida - precoEntrada
                                    : precoEntrada - precoSaida);
   return (movimento / tamanhoTick) * valorTick * volume;
}

//+------------------------------------------------------------------+
//| Totais das operacoes reais deste magic e simbolo                  |
//+------------------------------------------------------------------+
void RegistrarResultadoReal(const double valor)
{
   saidasReais++;
   saldoReal += valor;
   if(valor >= 0.0)
      ganhosReais += valor;
   else
      perdasReais += MathAbs(valor);
}

void RecalcularTotaisReais()
{
   saidasReais = 0;
   ganhosReais = 0.0;
   perdasReais = 0.0;
   saldoReal = 0.0;

   if(!HistorySelect(0, TimeCurrent()))
      return;

   long ids[];
   double resultados[];
   bool encerradas[];
   int totalDeals = HistoryDealsTotal();

   for(int i = 0; i < totalDeals; i++)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0 ||
         HistoryDealGetString(deal, DEAL_SYMBOL) != _Symbol ||
         (ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagicNumber)
         continue;

      long idPosicao = HistoryDealGetInteger(deal, DEAL_POSITION_ID);
      int indice = -1;
      for(int j = 0; j < ArraySize(ids); j++)
      {
         if(ids[j] == idPosicao)
         {
            indice = j;
            break;
         }
      }

      if(indice < 0)
      {
         indice = ArraySize(ids);
         ArrayResize(ids, indice + 1);
         ArrayResize(resultados, indice + 1);
         ArrayResize(encerradas, indice + 1);
         ids[indice] = idPosicao;
         resultados[indice] = 0.0;
         encerradas[indice] = false;
      }

      resultados[indice] += HistoryDealGetDouble(deal, DEAL_PROFIT) +
                            HistoryDealGetDouble(deal, DEAL_SWAP) +
                            HistoryDealGetDouble(deal, DEAL_COMMISSION) +
                            HistoryDealGetDouble(deal, DEAL_FEE);

      ENUM_DEAL_ENTRY entrada =
         (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entrada == DEAL_ENTRY_OUT || entrada == DEAL_ENTRY_OUT_BY)
         encerradas[indice] = true;
   }

   for(int i = 0; i < ArraySize(ids); i++)
   {
      if(encerradas[i])
         RegistrarResultadoReal(resultados[i]);
   }
}

double CalcularResultadoPosicaoReal(const long idPosicao)
{
   double total = 0.0;
   if(!HistorySelect(0, TimeCurrent()))
      return total;

   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0 ||
         HistoryDealGetInteger(deal, DEAL_POSITION_ID) != idPosicao ||
         HistoryDealGetString(deal, DEAL_SYMBOL) != _Symbol)
         continue;

      total += HistoryDealGetDouble(deal, DEAL_PROFIT) +
               HistoryDealGetDouble(deal, DEAL_SWAP) +
               HistoryDealGetDouble(deal, DEAL_COMMISSION) +
               HistoryDealGetDouble(deal, DEAL_FEE);
   }

   return total;
}

bool ObterEntradaReal(const long idPosicao,
                      datetime &horarioEntrada,
                      double &precoEntrada)
{
   if(!HistorySelect(0, TimeCurrent()))
      return false;

   bool encontrada = false;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0 ||
         HistoryDealGetInteger(deal, DEAL_POSITION_ID) != idPosicao ||
         HistoryDealGetString(deal, DEAL_SYMBOL) != _Symbol ||
         (ulong)HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagicNumber)
         continue;

      ENUM_DEAL_ENTRY entrada =
         (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entrada != DEAL_ENTRY_IN)
         continue;

      datetime horario = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);
      if(!encontrada || horario < horarioEntrada)
      {
         encontrada = true;
         horarioEntrada = horario;
         precoEntrada = HistoryDealGetDouble(deal, DEAL_PRICE);
      }
   }

   return encontrada;
}

//+------------------------------------------------------------------+
//| Linha e valor central de uma operacao real encerrada              |
//+------------------------------------------------------------------+
void DesenharResultadoReal(const ulong dealSaida,
                           const datetime horarioEntrada,
                           const double precoEntrada,
                           const datetime horarioSaida,
                           const double precoSaida,
                           const double resultado)
{
   string base = "surfista_004_real_" + StringFormat("%I64u", dealSaida);
   color cor = (resultado > 0.0 ? clrLimeGreen
                                : (resultado < 0.0 ? clrRed : clrSilver));

   string nomeLinha = base + "_linha";
   ObjectCreate(0, nomeLinha, OBJ_TREND, 0,
                horarioEntrada, precoEntrada, horarioSaida, precoSaida);
   ObjectSetInteger(0, nomeLinha, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, nomeLinha, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, nomeLinha, OBJPROP_STYLE, STYLE_DOT);
   ObjectSetInteger(0, nomeLinha, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, nomeLinha, OBJPROP_BACK, true);

   datetime horarioMeio = horarioEntrada + (horarioSaida - horarioEntrada) / 2;
   double precoMeio = (precoEntrada + precoSaida) / 2.0;
   string nomeValor = base + "_resultado";
   ObjectCreate(0, nomeValor, OBJ_TEXT, 0, horarioMeio, precoMeio);
   ObjectSetString(0, nomeValor, OBJPROP_TEXT,
                   FormatarValorMonetario(resultado, true));
   ObjectSetInteger(0, nomeValor, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, nomeValor, OBJPROP_FONTSIZE, 9);
   ObjectSetString(0, nomeValor, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, nomeValor, OBJPROP_ANCHOR, ANCHOR_CENTER);
   ObjectSetInteger(0, nomeValor, OBJPROP_BACK, false);
}

//+------------------------------------------------------------------+
//| Indica quando nenhuma ordem real pode ser enviada                 |
//+------------------------------------------------------------------+
bool ModoSimulacaoAtivo()
{
   return (!InpExecutarOrdens ||
           !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
           !MQLInfoInteger(MQL_TRADE_ALLOWED));
}

//+------------------------------------------------------------------+
//| Reconstroi entradas e saidas no trecho atualmente visivel         |
//+------------------------------------------------------------------+
void AtualizarSimulacaoVisivel(const bool forcar)
{
   if(handleCurvas == INVALID_HANDLE || BarsCalculated(handleCurvas) < 3)
      return;

   long primeiraLong = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   long quantidadeLong = ChartGetInteger(0, CHART_VISIBLE_BARS, 0);
   datetime barraAtual = iTime(_Symbol, TIMEFRAME_SINAL, 0);

   if(primeiraLong < 0 || quantidadeLong <= 0)
      return;

   if(!forcar && primeiraLong == primeiraBarraVisivelAnterior &&
      quantidadeLong == quantidadeVisivelAnterior &&
      barraAtual == barraAtualSimulacaoAnterior)
      return;

   int totalBarras = Bars(_Symbol, TIMEFRAME_SINAL);
   if(totalBarras < MathMax(InpPeriodoRapido, InpPeriodoLento) * 6 + 3)
      return;

   int primeiraVisivel = (int)MathMin(primeiraLong, totalBarras - 2);
   int ultimaVisivel = MathMax(primeiraVisivel - (int)quantidadeLong + 1, 0);

   // O trecho anterior serve para descobrir se uma posicao ja estaria aberta
   // ao chegar na borda esquerda visivel.
   int maisAntiga = MathMin(totalBarras - 2, primeiraVisivel + 1000);
   int quantidadeCopiar = maisAntiga + 2;

   double rapida[];
   double lenta[];
   MqlRates taxas[];
   ArrayResize(rapida, quantidadeCopiar);
   ArrayResize(lenta, quantidadeCopiar);
   ArrayResize(taxas, quantidadeCopiar);
   ArraySetAsSeries(rapida, true);
   ArraySetAsSeries(lenta, true);
   ArraySetAsSeries(taxas, true);

   if(CopyBuffer(handleCurvas, 0, 0, quantidadeCopiar, rapida) != quantidadeCopiar ||
      CopyBuffer(handleCurvas, 1, 0, quantidadeCopiar, lenta) != quantidadeCopiar ||
      CopyRates(_Symbol, TIMEFRAME_SINAL, 0, quantidadeCopiar, taxas) != quantidadeCopiar)
      return;

   RemoverObjetosSimulacao();

   int posicao = 0; // 1=compra, -1=venda
   double precoEntrada = 0.0;
   datetime horarioEntrada = 0;
   double stop = 0.0;
   double alvo = 0.0;
   int sequencia = 0;
   entradasSimuladasVisiveis = 0;
   saidasSimuladasVisiveis = 0;
   ganhosSimuladosVisiveis = 0.0;
   perdasSimuladasVisiveis = 0.0;
   saldoSimuladoVisivel = 0.0;

   double distanciaMinima = DistanciaMinimaStops();
   double distanciaStop = (InpStopLossPontos > 0.0
                           ? MathMax(InpStopLossPontos * _Point, distanciaMinima)
                           : 0.0);
   double distanciaAlvo = (InpTakeProfitPontos > 0.0
                           ? MathMax(InpTakeProfitPontos * _Point, distanciaMinima)
                           : 0.0);

   // Percorre da esquerda para a direita. O cruzamento da vela shift+1 e
   // executado na abertura da vela shift, como ocorre ao surgir uma nova M5.
   for(int shift = maisAntiga - 1; shift >= ultimaVisivel; shift--)
   {
      int velaSinal = shift + 1;
      bool cruzouCima = (rapida[velaSinal + 1] <= lenta[velaSinal + 1] &&
                         rapida[velaSinal] > lenta[velaSinal]);
      bool cruzouBaixo = (rapida[velaSinal + 1] >= lenta[velaSinal + 1] &&
                          rapida[velaSinal] < lenta[velaSinal]);
      bool estaVisivel = (shift <= primeiraVisivel && shift >= ultimaVisivel);
      bool dentroHorario = EstaNoHorarioHistorico(taxas[shift].time);

      if(!dentroHorario && InpFecharForaDoHorario && posicao != 0)
      {
         if(estaVisivel)
            DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                  taxas[shift].time, taxas[shift].open,
                                  posicao, "HORARIO");
         posicao = 0;
      }

      bool spreadOk = (InpSpreadMaximoPontos <= 0.0 ||
                       taxas[shift].spread <= InpSpreadMaximoPontos);
      int sinal = (cruzouCima ? 1 : (cruzouBaixo ? -1 : 0));

      if(dentroHorario && spreadOk && sinal != 0 && sinal != posicao)
      {
         if(posicao != 0 && InpInverterNoCruzamento)
         {
            if(estaVisivel)
               DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                     taxas[shift].time, taxas[shift].open,
                                     posicao, "CRUZAMENTO");
            posicao = 0;
         }

         if(posicao == 0)
         {
            sequencia++;
            posicao = sinal;
            precoEntrada = taxas[shift].open;
            horarioEntrada = taxas[shift].time;
            stop = 0.0;
            alvo = 0.0;

            if(posicao == 1)
            {
               if(distanciaStop > 0.0)
                  stop = NormalizarPreco(precoEntrada - distanciaStop);
               if(distanciaAlvo > 0.0)
                  alvo = NormalizarPreco(precoEntrada + distanciaAlvo);
            }
            else
            {
               if(distanciaStop > 0.0)
                  stop = NormalizarPreco(precoEntrada + distanciaStop);
               if(distanciaAlvo > 0.0)
                  alvo = NormalizarPreco(precoEntrada - distanciaAlvo);
            }

            if(estaVisivel)
            {
               DesenharEntradaSimulada(sequencia, horarioEntrada,
                                       precoEntrada, posicao);
               entradasSimuladasVisiveis++;
            }
         }
      }

      if(posicao == 0)
         continue;

      bool atingiuStop = false;
      bool atingiuAlvo = false;
      if(posicao == 1)
      {
         atingiuStop = (stop > 0.0 && taxas[shift].low <= stop);
         atingiuAlvo = (alvo > 0.0 && taxas[shift].high >= alvo);
      }
      else
      {
         atingiuStop = (stop > 0.0 && taxas[shift].high >= stop);
         atingiuAlvo = (alvo > 0.0 && taxas[shift].low <= alvo);
      }

      // Sem ticks nao e possivel saber qual veio primeiro na mesma vela.
      // A simulacao usa o stop primeiro como hipotese conservadora.
      if(atingiuStop || atingiuAlvo)
      {
         double precoSaida = (atingiuStop ? stop : alvo);
         string motivo = (atingiuStop ? "STOP" : "ALVO");
         if(estaVisivel)
            DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                  taxas[shift].time, precoSaida,
                                  posicao, motivo);
         posicao = 0;
      }
   }

   objetosSimulacaoPresentes = true;
   primeiraBarraVisivelAnterior = primeiraLong;
   quantidadeVisivelAnterior = quantidadeLong;
   barraAtualSimulacaoAnterior = barraAtual;
   ultimoEstado = "SIMULACAO VISUAL: " +
                  IntegerToString(entradasSimuladasVisiveis) +
                  " entrada(s) no trecho visivel";
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Horario aplicado a uma vela historica                             |
//+------------------------------------------------------------------+
bool EstaNoHorarioHistorico(const datetime horario)
{
   if(!InpUsarFiltroHorario)
      return true;

   MqlDateTime dataHora;
   TimeToStruct(horario, dataHora);
   int atual = dataHora.hour * 60 + dataHora.min;
   int inicio = InpHoraInicio * 60 + InpMinutoInicio;
   int fim = InpHoraFim * 60 + InpMinutoFim;

   if(inicio <= fim)
      return (atual >= inicio && atual <= fim);
   return (atual >= inicio || atual <= fim);
}

//+------------------------------------------------------------------+
//| Desenho das operacoes hipoteticas                                 |
//+------------------------------------------------------------------+
void DesenharEntradaSimulada(const int sequencia,
                             const datetime horario,
                             const double preco,
                             const int posicao)
{
   string id = IntegerToString(sequencia) + "_" + IntegerToString((int)horario);
   string base = PREFIXO_SIMULACAO + id + "_entrada";
   color cor = (posicao == 1 ? clrLimeGreen : clrTomato);
   string texto = (posicao == 1 ? "SIM COMPRA" : "SIM VENDA");

   ObjectCreate(0, base, (posicao == 1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL),
                0, horario, preco);
   ObjectSetInteger(0, base, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, base, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, base, OBJPROP_BACK, false);
   ObjectSetString(0, base, OBJPROP_TOOLTIP,
                   texto + " em " + DoubleToString(preco, _Digits));

   string nomeTexto = base + "_texto";
   ObjectCreate(0, nomeTexto, OBJ_TEXT, 0, horario, preco);
   ObjectSetString(0, nomeTexto, OBJPROP_TEXT, texto);
   ObjectSetInteger(0, nomeTexto, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, nomeTexto, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, nomeTexto, OBJPROP_ANCHOR,
                    (posicao == 1 ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER));
}

void DesenharSaidaSimulada(const int sequencia,
                           const datetime horarioEntrada,
                           const double precoEntrada,
                           const datetime horarioSaida,
                           const double precoSaida,
                           const int posicao,
                           const string motivo)
{
   string id = IntegerToString(sequencia) + "_" + IntegerToString((int)horarioSaida);
   string base = PREFIXO_SIMULACAO + id + "_saida";
   double pontos = ((posicao == 1 ? precoSaida - precoEntrada
                                  : precoEntrada - precoSaida) / _Point);
   double valor = CalcularResultadoSimulado(posicao, precoEntrada, precoSaida);
   color corResultado = (valor > 0.0 ? clrLimeGreen
                                     : (valor < 0.0 ? clrRed : clrSilver));
   string valorFormatado = FormatarValorMonetario(valor, true);

   saidasSimuladasVisiveis++;
   saldoSimuladoVisivel += valor;
   if(valor >= 0.0)
      ganhosSimuladosVisiveis += valor;
   else
      perdasSimuladasVisiveis += MathAbs(valor);

   ObjectCreate(0, base, OBJ_ARROW, 0, horarioSaida, precoSaida);
   ObjectSetInteger(0, base, OBJPROP_ARROWCODE, 251);
   ObjectSetInteger(0, base, OBJPROP_COLOR, clrGold);
   ObjectSetInteger(0, base, OBJPROP_WIDTH, 2);
   ObjectSetString(0, base, OBJPROP_TOOLTIP,
                   "SIM SAIDA " + motivo + " | " +
                   DoubleToString(pontos, 1) + " pontos | " +
                   valorFormatado);

   string nomeTexto = base + "_texto";
   ObjectCreate(0, nomeTexto, OBJ_TEXT, 0, horarioSaida, precoSaida);
   ObjectSetString(0, nomeTexto, OBJPROP_TEXT, "SIM SAIDA " + motivo);
   ObjectSetInteger(0, nomeTexto, OBJPROP_COLOR, clrGold);
   ObjectSetInteger(0, nomeTexto, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, nomeTexto, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);

   string nomeLinha = base + "_linha";
   ObjectCreate(0, nomeLinha, OBJ_TREND, 0,
                horarioEntrada, precoEntrada, horarioSaida, precoSaida);
   ObjectSetInteger(0, nomeLinha, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, nomeLinha, OBJPROP_COLOR, corResultado);
   ObjectSetInteger(0, nomeLinha, OBJPROP_STYLE, STYLE_DOT);
   ObjectSetInteger(0, nomeLinha, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, nomeLinha, OBJPROP_BACK, true);

   // Valor financeiro centralizado entre a entrada e a saida.
   datetime horarioMeio = horarioEntrada + (horarioSaida - horarioEntrada) / 2;
   double precoMeio = (precoEntrada + precoSaida) / 2.0;
   string nomeResultado = base + "_resultado";
   ObjectCreate(0, nomeResultado, OBJ_TEXT, 0, horarioMeio, precoMeio);
   ObjectSetString(0, nomeResultado, OBJPROP_TEXT, valorFormatado);
   ObjectSetInteger(0, nomeResultado, OBJPROP_COLOR, corResultado);
   ObjectSetInteger(0, nomeResultado, OBJPROP_FONTSIZE, 9);
   ObjectSetString(0, nomeResultado, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, nomeResultado, OBJPROP_ANCHOR, ANCHOR_CENTER);
   ObjectSetInteger(0, nomeResultado, OBJPROP_BACK, false);
}

void RemoverObjetosSimulacao()
{
   ObjectsDeleteAll(0, PREFIXO_SIMULACAO);
   objetosSimulacaoPresentes = false;
   entradasSimuladasVisiveis = 0;
   saidasSimuladasVisiveis = 0;
   ganhosSimuladosVisiveis = 0.0;
   perdasSimuladasVisiveis = 0.0;
   saldoSimuladoVisivel = 0.0;
}

//+------------------------------------------------------------------+
//| Cria seta e texto no ponto exato da negociacao                    |
//+------------------------------------------------------------------+
void CriarMarcadorNegociacao(const ulong deal,
                             const datetime horario,
                             const double preco,
                             const ENUM_DEAL_TYPE tipo,
                             const ENUM_DEAL_ENTRY entrada,
                             const string rotulo,
                             const double lucro)
{
   string id = StringFormat("%I64u", deal);
   string nomeSeta = "surfista_004_deal_" + id;
   string nomeTexto = nomeSeta + "_texto";
   bool ehEntrada = (entrada == DEAL_ENTRY_IN || entrada == DEAL_ENTRY_INOUT);
   color cor = clrGold;

   if(ehEntrada && tipo == DEAL_TYPE_BUY)
   {
      cor = clrLimeGreen;
      ObjectCreate(0, nomeSeta, OBJ_ARROW_BUY, 0, horario, preco);
   }
   else if(ehEntrada && tipo == DEAL_TYPE_SELL)
   {
      cor = clrTomato;
      ObjectCreate(0, nomeSeta, OBJ_ARROW_SELL, 0, horario, preco);
   }
   else
   {
      ObjectCreate(0, nomeSeta, OBJ_ARROW, 0, horario, preco);
      ObjectSetInteger(0, nomeSeta, OBJPROP_ARROWCODE, 251);
   }

   ObjectSetInteger(0, nomeSeta, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, nomeSeta, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, nomeSeta, OBJPROP_BACK, false);
   ObjectSetInteger(0, nomeSeta, OBJPROP_SELECTABLE, true);
   ObjectSetString(0, nomeSeta, OBJPROP_TOOLTIP,
                   rotulo + " em " + DoubleToString(preco, _Digits));

   string texto = rotulo;
   if(!ehEntrada)
      texto += " | " + DoubleToString(lucro, 2);

   ObjectCreate(0, nomeTexto, OBJ_TEXT, 0, horario, preco);
   ObjectSetString(0, nomeTexto, OBJPROP_TEXT, texto);
   ObjectSetInteger(0, nomeTexto, OBJPROP_COLOR, cor);
   ObjectSetInteger(0, nomeTexto, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, nomeTexto, OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, nomeTexto, OBJPROP_ANCHOR,
                    (tipo == DEAL_TYPE_BUY ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER));
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Painel de estado e posicao no grafico                             |
//+------------------------------------------------------------------+
void AtualizarPainel(const double t3Rapida,
                     const double t3Lenta,
                     const string estado)
{
   string posicao = "nenhuma";
   string detalhesPosicao = "";

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      ENUM_POSITION_TYPE tipo = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      posicao = (tipo == POSITION_TYPE_BUY ? "COMPRADA" : "VENDIDA");
      detalhesPosicao =
         "Ticket: " + StringFormat("%I64u", ticket) + "\n" +
         "Entrada: " + DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN), _Digits) + "\n" +
         "Volume: " + DoubleToString(PositionGetDouble(POSITION_VOLUME), 2) + "\n" +
         "Stop: " + DoubleToString(PositionGetDouble(POSITION_SL), _Digits) + "\n" +
         "Alvo: " + DoubleToString(PositionGetDouble(POSITION_TP), _Digits) + "\n" +
         "Resultado atual: " + DoubleToString(PositionGetDouble(POSITION_PROFIT), 2) + "\n";
      break;
   }

   string estadoOrdens = "SIMULACAO (PARAMETRO DESLIGADO)";
   if(InpExecutarOrdens)
   {
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
         !MQLInfoInteger(MQL_TRADE_ALLOWED))
         estadoOrdens = "SIMULACAO (BLOQUEADAS PELO MT5)";
      else
         estadoOrdens = "LIGADAS";
   }

   string resumoResultados;
   if(ModoSimulacaoAtivo())
   {
      resumoResultados =
         "Entradas simuladas visiveis: " +
         IntegerToString(entradasSimuladasVisiveis) + "\n" +
         "Operacoes simuladas encerradas: " +
         IntegerToString(saidasSimuladasVisiveis) + "\n" +
         "Ganhos simulados: " +
         FormatarValorMonetario(ganhosSimuladosVisiveis, true) + "\n" +
         "Perdas simuladas: " +
         FormatarValorMonetario(-perdasSimuladasVisiveis, false) + "\n" +
         "Saldo simulado: " +
         FormatarValorMonetario(saldoSimuladoVisivel, true) + "\n";
   }
   else
   {
      resumoResultados =
         "Operacoes reais encerradas: " + IntegerToString(saidasReais) + "\n" +
         "Ganhos reais: " + FormatarValorMonetario(ganhosReais, true) + "\n" +
         "Perdas reais: " + FormatarValorMonetario(-perdasReais, false) + "\n" +
         "Saldo real: " + FormatarValorMonetario(saldoReal, true) + "\n";
   }

   Comment("Surfista 004 - Tillson T3 M5\n",
           "T3 rapida (", InpPeriodoRapido, "): ",
           DoubleToString(t3Rapida, _Digits), "\n",
           "T3 lenta (", InpPeriodoLento, "): ",
           DoubleToString(t3Lenta, _Digits), "\n",
           "Fatores rapida/lenta: ", DoubleToString(InpFatorRapido, 2),
           " / ", DoubleToString(InpFatorLento, 2), "\n",
           "Posicao: ", posicao, "\n",
           detalhesPosicao,
           resumoResultados,
           "Estado: ", estado, "\n",
           "Ordens: ", estadoOrdens);
}
