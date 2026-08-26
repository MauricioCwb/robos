//+------------------------------------------------------------------+
//|                                                 surfista_020.mq5 |
//|        Expert Advisor: cruzamento de duas medias Tillson T3 M5  |
//+------------------------------------------------------------------+
#property strict
#property version   "20.00"
#property description "EA para MT5 baseado no cruzamento de duas medias Tillson T3 no M5."

#include <Trade/Trade.mqh>

input group "Sinal Tillson T3"
input int                InpPeriodoRapido          = 3;
input double             InpFatorRapido            = 0.50;
input int                InpPeriodoLento           = 5;
input double             InpFatorLento             = 0.50;
input ENUM_APPLIED_PRICE InpPrecoAplicado          = PRICE_CLOSE;

input group "Execucao"
input bool               InpModoSimulado           = false;
input double             InpLote                   = 0.01;
input ulong              InpMagicNumber            = 530070;
input int                InpDesvioMaximoPontos     = 20;
input double             InpSpreadMaximoPontos     = 0.0;

input group "Limite diario"
input double             InpStopGainDiarioPontos   = 1000.0;
input double             InpStopLossDiarioPontos   = 2000.0;
input double             InpLucroParaAguardarCruzamento = 500.0;

input group "Horario do servidor da corretora"
input bool               InpUsarFiltroHorario      = true;
input int                InpHoraInicio             = 9;
input int                InpMinutoInicio           = 5;
input int                InpHoraFim                = 18;
input int                InpMinutoFim              = 0;

const ENUM_TIMEFRAMES TIMEFRAME_SINAL = PERIOD_M5;
const int             BARRAS_MINIMAS  = 200;
const string          PREFIXO_SIMULACAO = "surfista_020_sim_";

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
double   ganhosSimuladosPontos = 0.0;
double   perdasSimuladasPontos = 0.0;
double   saldoSimuladoPontos = 0.0;
double   totalGeralSimuladoPontos = 0.0;
double   resultadoAbertoSimuladoPontos = 0.0;
int      entradasSimuladasTotais = 0;
int      saidasSimuladasTotais = 0;
double   ganhosSimuladosTotaisPontos = 0.0;
double   perdasSimuladasTotaisPontos = 0.0;
int      posicaoSimuladaAtual = 0;
double   precoEntradaSimuladaAtual = 0.0;
double   resultadoRealizadoDiaSimuladoPontos = 0.0;
bool     simulacaoTotalCalculada = false;
int      chavesDiasSimulados[];
double   resultadosDiasSimuladosPontos[];
int      saidasReais = 0;
double   ganhosReaisPontos = 0.0;
double   perdasReaisPontos = 0.0;
double   saldoRealPontos = 0.0;
int      ultimoLadoCurvas = 0;
bool     sessaoEstavaAberta = false;
int      chaveDiaControle = 0;
double   resultadoRealizadoDiaPontos = 0.0;
bool     stopGainDiarioAtingido = false;
bool     stopLossDiarioAtingido = false;
bool     aguardandoCruzamentoStopGain = false;
double   resultadoDiaSimuladoPontos = 0.0;
bool     stopGainDiaSimuladoAtingido = false;
bool     stopLossDiaSimuladoAtingido = false;
bool     stopGainSimuladoAguardandoCruzamento = false;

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

   if(InpLote <= 0.0 || InpStopGainDiarioPontos < 0.0 ||
      InpStopLossDiarioPontos < 0.0 ||
      InpLucroParaAguardarCruzamento < 0.0)
   {
      Print("Parametros invalidos de lote ou stop gain diario.");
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
      Print("O Surfista 020 deve ser colocado em um grafico M5 para desenhar as curvas corretamente.");
      return INIT_PARAMETERS_INCORRECT;
   }

   RemoverTextosOperacoesAntigas();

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

   // O primeiro tick dentro da sessao define o lado atual e pode gerar a
   // entrada inicial imediatamente.
   ultimaBarraM5 = iTime(_Symbol, TIMEFRAME_SINAL, 0);
   RecalcularTotaisReais();
   AtualizarControleDiario(true);
   EventSetTimer(1);

   AtualizarPainel(0.0, 0.0, "Aguardando o primeiro tick dentro da sessao");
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
   double t3RapidaAtual = 0.0;
   double t3LentaAtual = 0.0;

   if(!ObterValoresAtuaisDasCurvas(t3RapidaAtual, t3LentaAtual))
   {
      ultimoEstado = "Curvas T3 ainda sem dados suficientes";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   ultimaT3Rapida = t3RapidaAtual;
   ultimaT3Lenta = t3LentaAtual;

   int ladoAtual = 0;
   if(t3RapidaAtual > t3LentaAtual)
      ladoAtual = 1;
   else if(t3RapidaAtual < t3LentaAtual)
      ladoAtual = -1;

   if(ladoAtual == 0)
   {
      ultimoEstado = "Curvas temporariamente sobrepostas";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(ModoSimulacaoAtivo())
   {
      bool houveCruzamento = false;
      if(ultimoLadoCurvas == 0)
         ultimoLadoCurvas = ladoAtual;
      else
      {
         houveCruzamento = (ladoAtual != ultimoLadoCurvas);
         if(houveCruzamento)
            ultimoLadoCurvas = ladoAtual;
      }

      AtualizarResultadoAtualSimulado();
      bool tocouStopLossDia =
         (InpStopLossDiarioPontos > 0.0 &&
          !stopLossDiaSimuladoAtingido &&
          resultadoDiaSimuladoPontos <= -InpStopLossDiarioPontos);
      bool tocouStopGainDia =
         (InpStopGainDiarioPontos > 0.0 &&
          !stopGainDiaSimuladoAtingido &&
          !stopGainSimuladoAguardandoCruzamento &&
          resultadoDiaSimuladoPontos >= InpStopGainDiarioPontos);

      if(!simulacaoTotalCalculada || houveCruzamento ||
         tocouStopLossDia || tocouStopGainDia)
      {
         AtualizarSimulacaoVisivel(true);
         AtualizarResultadoAtualSimulado();
         if(houveCruzamento)
            ultimoEstado = (ladoAtual == 1
                            ? "SIMULACAO | cruzamento de COMPRA em tempo real"
                            : "SIMULACAO | cruzamento de VENDA em tempo real");
      }
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(objetosSimulacaoPresentes)
      RemoverObjetosSimulacao();

   AtualizarControleDiario(false);

   if(!EstaNoHorarioDeOperacao())
   {
      bool tinhaPosicao = (ExistePosicaoDoEA(POSITION_TYPE_BUY) ||
                           ExistePosicaoDoEA(POSITION_TYPE_SELL));
      if(tinhaPosicao && !FecharPosicoesDoEA())
         ultimoEstado = "Falha ao encerrar posicao fora do horario";
      else
         ultimoEstado = "Sessao encerrada | aguardando 09:05";

      sessaoEstavaAberta = false;
      ultimoLadoCurvas = ladoAtual;
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(VerificarLimitesDiarios())
   {
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   // No primeiro tick dentro da sessao, entra imediatamente conforme o lado
   // atual das Tillson. Se a ordem estiver temporariamente impedida, tenta
   // novamente nos ticks seguintes enquanto continuar sem posicao.
   if(!sessaoEstavaAberta)
   {
      ultimoLadoCurvas = ladoAtual;

      if(ExistePosicaoDoEA(POSITION_TYPE_BUY) ||
         ExistePosicaoDoEA(POSITION_TYPE_SELL))
      {
         sessaoEstavaAberta = true;
         ultimoEstado = "Sessao iniciada | posicao existente mantida";
         AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
         return;
      }

      if(ExistePosicaoEstranhaNoSimbolo())
      {
         ultimoEstado = "Entrada inicial bloqueada: posicao de outro magic neste ativo";
         AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
         return;
      }

      if(!SpreadPermitido())
      {
         ultimoEstado = "Entrada inicial aguardando spread permitido";
         AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
         return;
      }

      if(ladoAtual == 1)
         ProcessarSinal(POSITION_TYPE_BUY);
      else
         ProcessarSinal(POSITION_TYPE_SELL);

      sessaoEstavaAberta = (ExistePosicaoDoEA(POSITION_TYPE_BUY) ||
                            ExistePosicaoDoEA(POSITION_TYPE_SELL));
      if(!sessaoEstavaAberta)
         ultimoEstado = "Entrada inicial nao executada | tentando novamente";

      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   bool houveCruzamento = (ladoAtual != ultimoLadoCurvas);
   if(houveCruzamento)
      ultimoLadoCurvas = ladoAtual;

   if(!houveCruzamento)
   {
      ultimoEstado = (aguardandoCruzamentoStopGain
                      ? "STOP GAIN tocado | lucro da operacao acima da excecao | aguardando cruzamento"
                      : "Monitorando cruzamento a cada tick");
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(ExistePosicaoEstranhaNoSimbolo())
   {
      ultimoEstado = "Bloqueado: existe posicao de outro magic neste ativo";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(!SpreadPermitido() && !aguardandoCruzamentoStopGain)
   {
      ultimoEstado = "Sinal ignorado: spread acima do limite";
      AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
      return;
   }

   if(ladoAtual == 1)
      ProcessarSinal(POSITION_TYPE_BUY);
   else
      ProcessarSinal(POSITION_TYPE_SELL);

   AtualizarPainel(t3RapidaAtual, t3LentaAtual, ultimoEstado);
}

//+------------------------------------------------------------------+
//| Atualiza a simulacao mesmo sem ticks e ao rolar/alterar o grafico |
//+------------------------------------------------------------------+
void OnTimer()
{
   if(ModoSimulacaoAtivo())
   {
      AtualizarSimulacaoVisivel(false);
      AtualizarResultadoAtualSimulado();
   }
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
   }

   CriarMarcadorNegociacao(trans.deal, horario, preco, tipo,
                           entrada, rotulo);

   if(entrada == DEAL_ENTRY_OUT || entrada == DEAL_ENTRY_OUT_BY)
   {
      datetime horarioEntrada = 0;
      double precoEntrada = 0.0;
      int direcao = 0;

      if(ObterEntradaReal(idPosicao, horarioEntrada, precoEntrada, direcao))
      {
         double resultadoPontos = CalcularPontos(direcao, precoEntrada, preco);
         DesenharResultadoReal(trans.deal, horarioEntrada, precoEntrada,
                               horario, preco, resultadoPontos);
         RegistrarResultadoReal(resultadoPontos);
      }
      else
         RecalcularTotaisReais();

      AtualizarControleDiario(true);
      if(!ExistePosicaoDoEA(POSITION_TYPE_BUY) &&
         !ExistePosicaoDoEA(POSITION_TYPE_SELL))
         aguardandoCruzamentoStopGain = false;
   }

   ultimoEstado = rotulo + " executada em " + DoubleToString(preco, _Digits);
   AtualizarPainel(ultimaT3Rapida, ultimaT3Lenta, ultimoEstado);
}

//+------------------------------------------------------------------+
//| Le os valores da vela atual, recalculados a cada tick             |
//+------------------------------------------------------------------+
bool ObterValoresAtuaisDasCurvas(double &rapidaAtual,
                                 double &lentaAtual)
{
   if(handleCurvas == INVALID_HANDLE || BarsCalculated(handleCurvas) < 2)
      return false;

   double rapida[1];
   double lenta[1];
   if(CopyBuffer(handleCurvas, 0, 0, 1, rapida) != 1 ||
      CopyBuffer(handleCurvas, 1, 0, 1, lenta) != 1)
      return false;

   rapidaAtual = rapida[0];
   lentaAtual = lenta[0];
   return (MathIsValidNumber(rapidaAtual) &&
           MathIsValidNumber(lentaAtual) &&
           rapidaAtual != EMPTY_VALUE && lentaAtual != EMPTY_VALUE);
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
//| Executa compra/venda e sempre inverte a posicao contraria         |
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
      if(!FecharPosicoesDoEA())
      {
         ultimoEstado = "Falha ao fechar a posicao contraria";
         return;
      }

      // O fechamento no cruzamento pode completar o stop gain diario.
      // Nesse caso, nao abre a operacao inversa.
      aguardandoCruzamentoStopGain = false;
      AtualizarControleDiario(true);
      if(stopLossDiarioAtingido)
      {
         ultimoEstado = "STOP LOSS DIARIO atingido | entradas bloqueadas ate amanha";
         return;
      }
      if(stopGainDiarioAtingido)
      {
         ultimoEstado = "STOP GAIN DIARIO atingido | entradas bloqueadas ate amanha";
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
   double volume = AjustarVolume(InpLote);
   bool enviado = false;

   if(tipo == POSITION_TYPE_BUY)
      enviado = trade.Buy(volume, _Symbol, 0.0, 0.0, 0.0, "Surfista 020 compra");
   else
      enviado = trade.Sell(volume, _Symbol, 0.0, 0.0, 0.0, "Surfista 020 venda");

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
      return (minutoAtual >= inicio && minutoAtual < fim);

   // Sessao que atravessa a meia-noite.
   return (minutoAtual >= inicio || minutoAtual < fim);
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
//| Formata um resultado em pontos do ativo                           |
//+------------------------------------------------------------------+
string FormatarPontos(const double pontos, const bool mostrarPositivo)
{
   string prefixo = "";
   if(pontos < -0.0000001)
      prefixo = "-";
   else if(pontos > 0.0000001 && mostrarPositivo)
      prefixo = "+";

   return prefixo + DoubleToString(MathAbs(pontos), 1) + " pts";
}

//+------------------------------------------------------------------+
//| Calcula pontos de compra (1) ou venda (-1)                        |
//+------------------------------------------------------------------+
double CalcularPontos(const int direcao,
                      const double precoEntrada,
                      const double precoSaida)
{
   if(_Point <= 0.0)
      return 0.0;

   double movimento = (direcao == 1 ? precoSaida - precoEntrada
                                    : precoEntrada - precoSaida);
   return movimento / _Point;
}

//+------------------------------------------------------------------+
//| Controle do stop gain diario em pontos                            |
//+------------------------------------------------------------------+
int ChaveData(const datetime horario)
{
   MqlDateTime dataHora;
   TimeToStruct(horario, dataHora);
   return dataHora.year * 10000 + dataHora.mon * 100 + dataHora.day;
}

datetime InicioDoDia(const datetime horario)
{
   MqlDateTime dataHora;
   TimeToStruct(horario, dataHora);
   dataHora.hour = 0;
   dataHora.min = 0;
   dataHora.sec = 0;
   return StructToTime(dataHora);
}

datetime HorarioNoCentroDoGrafico()
{
   long primeira = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   long quantidade = ChartGetInteger(0, CHART_VISIBLE_BARS, 0);
   int totalBarras = Bars(_Symbol, TIMEFRAME_SINAL);
   if(primeira < 0 || quantidade <= 0 || totalBarras <= 0)
      return TimeCurrent();

   int shiftCentro = (int)MathMax(primeira - quantidade / 2, 0);
   shiftCentro = MathMin(shiftCentro, totalBarras - 1);
   datetime horario = iTime(_Symbol, TIMEFRAME_SINAL, shiftCentro);
   return (horario > 0 ? horario : TimeCurrent());
}

void RegistrarResultadoDoDiaSimulado(const int chaveDia,
                                     const double resultadoPontos)
{
   int total = ArraySize(chavesDiasSimulados);
   if(total > 0 && chavesDiasSimulados[total - 1] == chaveDia)
   {
      resultadosDiasSimuladosPontos[total - 1] = resultadoPontos;
      return;
   }

   ArrayResize(chavesDiasSimulados, total + 1);
   ArrayResize(resultadosDiasSimuladosPontos, total + 1);
   chavesDiasSimulados[total] = chaveDia;
   resultadosDiasSimuladosPontos[total] = resultadoPontos;
}

double ResultadoSimuladoDoDiaNoCentro()
{
   int chaveCentro = ChaveData(HorarioNoCentroDoGrafico());
   for(int i = ArraySize(chavesDiasSimulados) - 1; i >= 0; i--)
   {
      if(chavesDiasSimulados[i] == chaveCentro)
         return resultadosDiasSimuladosPontos[i];
   }

   return 0.0;
}

double TotalSimuladoDoMesNoCentro()
{
   int chaveMesCentro = ChaveData(HorarioNoCentroDoGrafico()) / 100;
   double totalMes = 0.0;
   for(int i = 0; i < ArraySize(chavesDiasSimulados); i++)
   {
      if(chavesDiasSimulados[i] / 100 == chaveMesCentro)
         totalMes += resultadosDiasSimuladosPontos[i];
   }

   return totalMes;
}

double CalcularPontosRealizadosNoDia(const datetime referencia)
{
   datetime inicio = InicioDoDia(referencia);
   datetime fim = inicio + 86399;
   if(fim > TimeCurrent())
      fim = TimeCurrent();
   if(!HistorySelect(inicio, fim))
      return 0.0;

   long ids[];
   double entradasPreco[];
   double saidasPreco[];
   int direcoes[];
   bool possuemEntrada[];
   bool encerradas[];

   for(int i = 0; i < HistoryDealsTotal(); i++)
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
         ArrayResize(entradasPreco, indice + 1);
         ArrayResize(saidasPreco, indice + 1);
         ArrayResize(direcoes, indice + 1);
         ArrayResize(possuemEntrada, indice + 1);
         ArrayResize(encerradas, indice + 1);
         ids[indice] = idPosicao;
         entradasPreco[indice] = 0.0;
         saidasPreco[indice] = 0.0;
         direcoes[indice] = 0;
         possuemEntrada[indice] = false;
         encerradas[indice] = false;
      }

      ENUM_DEAL_ENTRY entrada =
         (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entrada == DEAL_ENTRY_IN && !possuemEntrada[indice])
      {
         entradasPreco[indice] = HistoryDealGetDouble(deal, DEAL_PRICE);
         ENUM_DEAL_TYPE tipo =
            (ENUM_DEAL_TYPE)HistoryDealGetInteger(deal, DEAL_TYPE);
         direcoes[indice] = (tipo == DEAL_TYPE_BUY ? 1 : -1);
         possuemEntrada[indice] = true;
      }
      else if(entrada == DEAL_ENTRY_OUT || entrada == DEAL_ENTRY_OUT_BY)
      {
         saidasPreco[indice] = HistoryDealGetDouble(deal, DEAL_PRICE);
         encerradas[indice] = true;
      }
   }

   double total = 0.0;
   for(int i = 0; i < ArraySize(ids); i++)
   {
      if(encerradas[i] && possuemEntrada[i])
         total += CalcularPontos(direcoes[i], entradasPreco[i], saidasPreco[i]);
   }

   return total;
}

double CalcularPontosRealizadosHoje()
{
   return CalcularPontosRealizadosNoDia(TimeCurrent());
}

double ResultadoFlutuantePontosEA()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return 0.0;

   double total = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      ENUM_POSITION_TYPE tipo =
         (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double entrada = PositionGetDouble(POSITION_PRICE_OPEN);
      double saida = (tipo == POSITION_TYPE_BUY ? tick.bid : tick.ask);
      total += CalcularPontos((tipo == POSITION_TYPE_BUY ? 1 : -1),
                              entrada, saida);
   }

   return total;
}

void AtualizarControleDiario(const bool forcar)
{
   int chaveAtual = ChaveData(TimeCurrent());
   bool mudouDia = (chaveAtual != chaveDiaControle);
   if(!forcar && !mudouDia)
      return;

   chaveDiaControle = chaveAtual;
   resultadoRealizadoDiaPontos = CalcularPontosRealizadosHoje();

   // Na virada do dia o bloqueio anterior sempre e liberado. Durante o mesmo
   // dia, uma meta ja acionada permanece bloqueada mesmo se houve derrapagem.
   if(mudouDia)
   {
      stopGainDiarioAtingido = false;
      stopLossDiarioAtingido = false;
      aguardandoCruzamentoStopGain = false;
   }

   if(InpStopLossDiarioPontos > 0.0 &&
      resultadoRealizadoDiaPontos <= -InpStopLossDiarioPontos)
   {
      stopLossDiarioAtingido = true;
      aguardandoCruzamentoStopGain = false;
   }

   if(InpStopGainDiarioPontos > 0.0 &&
      resultadoRealizadoDiaPontos >= InpStopGainDiarioPontos)
      stopGainDiarioAtingido = true;
}

bool VerificarLimitesDiarios()
{
   if(stopLossDiarioAtingido)
   {
      ultimoEstado = "STOP LOSS DIARIO atingido | entradas bloqueadas ate amanha";
      return true;
   }

   double resultadoFlutuante = ResultadoFlutuantePontosEA();
   double resultadoAtual = resultadoRealizadoDiaPontos + resultadoFlutuante;

   // O stop loss tem prioridade sobre a excecao do stop gain e sempre encerra
   // a posicao imediatamente ao atingir o limite diario negativo.
   if(InpStopLossDiarioPontos > 0.0 &&
      resultadoAtual <= -InpStopLossDiarioPontos)
   {
      stopLossDiarioAtingido = true;
      aguardandoCruzamentoStopGain = false;
      if(!FecharPosicoesDoEA())
      {
         ultimoEstado = "STOP LOSS DIARIO acionado | falha ao fechar posicao";
         return true;
      }

      AtualizarControleDiario(true);
      stopLossDiarioAtingido = true;
      ultimoEstado = "STOP LOSS DIARIO atingido: " +
                     FormatarPontos(resultadoRealizadoDiaPontos, true) +
                     " | bloqueado ate amanha";
      return true;
   }

   if(stopGainDiarioAtingido)
   {
      ultimoEstado = "STOP GAIN DIARIO atingido | entradas bloqueadas ate amanha";
      return true;
   }

   if(aguardandoCruzamentoStopGain)
   {
      ultimoEstado = "STOP GAIN tocado | aguardando o proximo cruzamento";
      return false;
   }

   if(InpStopGainDiarioPontos <= 0.0)
      return false;

   if(resultadoAtual < InpStopGainDiarioPontos)
      return false;

   // Excecao: se a operacao que levou o dia ate a meta estiver com lucro
   // superior ao limite configurado, deixa o lucro correr ate o cruzamento.
   if(resultadoFlutuante > InpLucroParaAguardarCruzamento &&
      (ExistePosicaoDoEA(POSITION_TYPE_BUY) ||
       ExistePosicaoDoEA(POSITION_TYPE_SELL)))
   {
      aguardandoCruzamentoStopGain = true;
      ultimoEstado = "STOP GAIN tocado | operacao com " +
                     FormatarPontos(resultadoFlutuante, true) +
                     " | aguardando cruzamento";
      return false;
   }

   // Trava imediatamente ao tocar a meta. A trava continua ativa mesmo se o
   // preco efetivo de fechamento sofrer pequena derrapagem.
   stopGainDiarioAtingido = true;
   if(!FecharPosicoesDoEA())
   {
      ultimoEstado = "STOP GAIN DIARIO acionado | falha ao fechar posicao";
      return true;
   }

   AtualizarControleDiario(true);
   stopGainDiarioAtingido = true;
   ultimoEstado = "STOP GAIN DIARIO atingido: " +
                  FormatarPontos(resultadoRealizadoDiaPontos, true) +
                  " | bloqueado ate amanha";
   return true;
}

//+------------------------------------------------------------------+
//| Totais das operacoes reais deste magic e simbolo                  |
//+------------------------------------------------------------------+
void RegistrarResultadoReal(const double pontos)
{
   saidasReais++;
   saldoRealPontos += pontos;
   if(pontos >= 0.0)
      ganhosReaisPontos += pontos;
   else
      perdasReaisPontos += MathAbs(pontos);
}

void RecalcularTotaisReais()
{
   saidasReais = 0;
   ganhosReaisPontos = 0.0;
   perdasReaisPontos = 0.0;
   saldoRealPontos = 0.0;

   if(!HistorySelect(0, TimeCurrent()))
      return;

   long ids[];
   double entradasPreco[];
   double saidasPreco[];
   int direcoes[];
   bool possuemEntrada[];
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
         ArrayResize(entradasPreco, indice + 1);
         ArrayResize(saidasPreco, indice + 1);
         ArrayResize(direcoes, indice + 1);
         ArrayResize(possuemEntrada, indice + 1);
         ArrayResize(encerradas, indice + 1);
         ids[indice] = idPosicao;
         entradasPreco[indice] = 0.0;
         saidasPreco[indice] = 0.0;
         direcoes[indice] = 0;
         possuemEntrada[indice] = false;
         encerradas[indice] = false;
      }

      ENUM_DEAL_ENTRY entrada =
         (ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal, DEAL_ENTRY);
      if(entrada == DEAL_ENTRY_IN && !possuemEntrada[indice])
      {
         entradasPreco[indice] = HistoryDealGetDouble(deal, DEAL_PRICE);
         ENUM_DEAL_TYPE tipo =
            (ENUM_DEAL_TYPE)HistoryDealGetInteger(deal, DEAL_TYPE);
         direcoes[indice] = (tipo == DEAL_TYPE_BUY ? 1 : -1);
         possuemEntrada[indice] = true;
      }
      else if(entrada == DEAL_ENTRY_OUT || entrada == DEAL_ENTRY_OUT_BY)
      {
         saidasPreco[indice] = HistoryDealGetDouble(deal, DEAL_PRICE);
         encerradas[indice] = true;
      }
   }

   for(int i = 0; i < ArraySize(ids); i++)
   {
      if(encerradas[i] && possuemEntrada[i])
         RegistrarResultadoReal(CalcularPontos(direcoes[i],
                                               entradasPreco[i],
                                               saidasPreco[i]));
   }
}

bool ObterEntradaReal(const long idPosicao,
                      datetime &horarioEntrada,
                      double &precoEntrada,
                      int &direcao)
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
         ENUM_DEAL_TYPE tipo =
            (ENUM_DEAL_TYPE)HistoryDealGetInteger(deal, DEAL_TYPE);
         direcao = (tipo == DEAL_TYPE_BUY ? 1 : -1);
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
                           const double resultadoPontos)
{
   string base = "surfista_020_real_" + StringFormat("%I64u", dealSaida);
   color cor = (resultadoPontos > 0.0 ? clrLimeGreen
                                      : (resultadoPontos < 0.0 ? clrRed : clrSilver));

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
                   FormatarPontos(resultadoPontos, true));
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
   return (InpModoSimulado ||
           !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
           !MQLInfoInteger(MQL_TRADE_ALLOWED));
}

void RegistrarResultadoSimuladoTotal(const double pontos)
{
   saidasSimuladasTotais++;
   totalGeralSimuladoPontos += pontos;
   if(pontos >= 0.0)
      ganhosSimuladosTotaisPontos += pontos;
   else
      perdasSimuladasTotaisPontos += MathAbs(pontos);
}

void AtualizarResultadoAtualSimulado()
{
   resultadoAbertoSimuladoPontos = 0.0;
   if(posicaoSimuladaAtual != 0)
   {
      double precoAtual = iClose(_Symbol, TIMEFRAME_SINAL, 0);
      if(precoAtual > 0.0)
         resultadoAbertoSimuladoPontos =
            CalcularPontos(posicaoSimuladaAtual,
                           precoEntradaSimuladaAtual,
                           precoAtual);
   }

   resultadoDiaSimuladoPontos = resultadoRealizadoDiaSimuladoPontos +
                                resultadoAbertoSimuladoPontos;
   if(simulacaoTotalCalculada)
      RegistrarResultadoDoDiaSimulado(ChaveData(TimeCurrent()),
                                      resultadoDiaSimuladoPontos);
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

   int totalBarras = MathMin(Bars(_Symbol, TIMEFRAME_SINAL),
                             BarsCalculated(handleCurvas));
   if(totalBarras < MathMax(InpPeriodoRapido, InpPeriodoLento) * 6 + 3)
      return;

   int primeiraVisivel = (int)MathMin(primeiraLong, totalBarras - 2);
   int ultimaVisivel = MathMax(primeiraVisivel - (int)quantidadeLong + 1, 0);

   // Uma unica simulacao percorre todo o historico disponivel. A janela do
   // grafico decide apenas quais objetos serao desenhados.
   int maisAntiga = totalBarras - 2;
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
   int sequencia = 0;
   entradasSimuladasVisiveis = 0;
   saidasSimuladasVisiveis = 0;
   ganhosSimuladosPontos = 0.0;
   perdasSimuladasPontos = 0.0;
   saldoSimuladoPontos = 0.0;
   totalGeralSimuladoPontos = 0.0;
   resultadoAbertoSimuladoPontos = 0.0;
   entradasSimuladasTotais = 0;
   saidasSimuladasTotais = 0;
   ganhosSimuladosTotaisPontos = 0.0;
   perdasSimuladasTotaisPontos = 0.0;
   posicaoSimuladaAtual = 0;
   precoEntradaSimuladaAtual = 0.0;
   resultadoRealizadoDiaSimuladoPontos = 0.0;
   ArrayResize(chavesDiasSimulados, 0);
   ArrayResize(resultadosDiasSimuladosPontos, 0);
   bool estavaDentroHorario = false;
   int chaveDiaSimulado = 0;
   double realizadoDiaSimulado = 0.0;
   bool bloqueadoDiaSimulado = false;
   bool stopGainBloqueouDiaSimulado = false;
   bool stopLossBloqueouDiaSimulado = false;
   bool aguardandoCruzamentoSimulado = false;
   resultadoDiaSimuladoPontos = 0.0;
   stopGainDiaSimuladoAtingido = false;
   stopLossDiaSimuladoAtingido = false;
   stopGainSimuladoAguardandoCruzamento = false;

   // Percorre da esquerda para a direita. Como o historico OHLC nao contem o
   // tick exato, o cruzamento e aproximado no fechamento da propria vela.
   for(int shift = maisAntiga - 1; shift >= 0; shift--)
   {
      bool cruzouCima = (rapida[shift + 1] <= lenta[shift + 1] &&
                         rapida[shift] > lenta[shift]);
      bool cruzouBaixo = (rapida[shift + 1] >= lenta[shift + 1] &&
                          rapida[shift] < lenta[shift]);
      bool estaVisivel = (shift <= primeiraVisivel && shift >= ultimaVisivel);
      bool dentroHorario = EstaNoHorarioHistorico(taxas[shift].time);
      bool inicioSessao = (dentroHorario &&
                           (!EstaNoHorarioHistorico(taxas[shift + 1].time) ||
                            (!InpUsarFiltroHorario && shift == maisAntiga - 1)));
      int chaveBarra = ChaveData(taxas[shift].time);
      if(chaveBarra != chaveDiaSimulado)
      {
         chaveDiaSimulado = chaveBarra;
         realizadoDiaSimulado = 0.0;
         bloqueadoDiaSimulado = false;
         stopGainBloqueouDiaSimulado = false;
         stopLossBloqueouDiaSimulado = false;
         aguardandoCruzamentoSimulado = false;
      }

      datetime horarioCruzamento = (shift == 0
                                     ? TimeCurrent()
                                     : taxas[shift].time +
                                      PeriodSeconds(TIMEFRAME_SINAL) - 1);
      double precoCruzamento = taxas[shift].close;

      // A sessao termina exatamente na abertura da vela das 18:00.
      if(!dentroHorario && estavaDentroHorario && posicao != 0)
      {
         double pontosSessao = CalcularPontos(posicao, precoEntrada,
                                              taxas[shift].open);
         if(estaVisivel)
            DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                  taxas[shift].time, taxas[shift].open,
                                  posicao, "FIM DA SESSAO");
         realizadoDiaSimulado += pontosSessao;
         RegistrarResultadoSimuladoTotal(pontosSessao);
         posicao = 0;
         aguardandoCruzamentoSimulado = false;

         if(InpStopLossDiarioPontos > 0.0 &&
            realizadoDiaSimulado <= -InpStopLossDiarioPontos)
         {
            bloqueadoDiaSimulado = true;
            stopLossBloqueouDiaSimulado = true;
         }
         else if(InpStopGainDiarioPontos > 0.0 &&
                 realizadoDiaSimulado >= InpStopGainDiarioPontos)
         {
            bloqueadoDiaSimulado = true;
            stopGainBloqueouDiaSimulado = true;
         }
      }
      estavaDentroHorario = dentroHorario;

      bool spreadOk = (InpSpreadMaximoPontos <= 0.0 ||
                       taxas[shift].spread <= InpSpreadMaximoPontos);

      // No historico nao ha o tick de abertura. Por isso, aproxima o lado das
      // Tillson no primeiro tick das 09:05 pelo ultimo valor fechado disponivel.
      if(inicioSessao && posicao == 0 && !bloqueadoDiaSimulado && spreadOk)
      {
         int ladoInicio = (rapida[shift + 1] > lenta[shift + 1] ? 1
                           : (rapida[shift + 1] < lenta[shift + 1] ? -1 : 0));
         if(ladoInicio != 0)
         {
            sequencia++;
            entradasSimuladasTotais++;
            posicao = ladoInicio;
            precoEntrada = taxas[shift].open;
            horarioEntrada = taxas[shift].time;

            if(estaVisivel)
            {
               DesenharEntradaSimulada(sequencia, horarioEntrada,
                                       precoEntrada, posicao);
               entradasSimuladasVisiveis++;
            }
         }
      }

      // O stop loss diario tem prioridade. A minima/maxima historica aproxima
      // o instante em que realizado + operacao aberta chegou ao limite.
      if(dentroHorario && posicao != 0 && !bloqueadoDiaSimulado &&
         InpStopLossDiarioPontos > 0.0)
      {
         double pontosAteStopLoss = -InpStopLossDiarioPontos -
                                    realizadoDiaSimulado;
         double precoStopLossDia = (posicao == 1
                                    ? precoEntrada + pontosAteStopLoss * _Point
                                    : precoEntrada - pontosAteStopLoss * _Point);
         bool tocouStopLoss = (posicao == 1
                               ? taxas[shift].low <= precoStopLossDia
                               : taxas[shift].high >= precoStopLossDia);
         if(tocouStopLoss)
         {
            datetime horarioStopLoss = (shift == 0 ? TimeCurrent()
                                         : taxas[shift].time +
                                           PeriodSeconds(TIMEFRAME_SINAL) / 2);
            if(estaVisivel)
               DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                     horarioStopLoss, precoStopLossDia, posicao,
                                     "STOP LOSS DIA");

            double pontosStopLossDia =
               CalcularPontos(posicao, precoEntrada, precoStopLossDia);
            realizadoDiaSimulado += pontosStopLossDia;
            RegistrarResultadoSimuladoTotal(pontosStopLossDia);
            posicao = 0;
            bloqueadoDiaSimulado = true;
            stopLossBloqueouDiaSimulado = true;
            aguardandoCruzamentoSimulado = false;
         }
      }

      // Aproxima o acionamento intrabar pela maxima/minima da vela historica.
      // O alvo da posicao aberta e a parcela que falta para a meta diaria.
      if(dentroHorario && posicao != 0 && !bloqueadoDiaSimulado &&
         !aguardandoCruzamentoSimulado && InpStopGainDiarioPontos > 0.0)
      {
         double restante = InpStopGainDiarioPontos - realizadoDiaSimulado;
         if(restante <= 0.0)
         {
            bloqueadoDiaSimulado = true;
            stopGainBloqueouDiaSimulado = true;
         }
         else
         {
            double precoMeta = (posicao == 1
                                ? precoEntrada + restante * _Point
                                : precoEntrada - restante * _Point);
            bool tocouMeta = (posicao == 1
                              ? taxas[shift].high >= precoMeta
                              : taxas[shift].low <= precoMeta);
            if(tocouMeta)
            {
               // Se a propria operacao contribui com mais de 500 pontos para
               // a meta, ela continua aberta ate o proximo cruzamento.
               if(restante > InpLucroParaAguardarCruzamento)
               {
                  aguardandoCruzamentoSimulado = true;
               }
               else
               {
                  datetime horarioMeta = (shift == 0 ? TimeCurrent()
                                           : taxas[shift].time +
                                             PeriodSeconds(TIMEFRAME_SINAL) / 2);
                  if(estaVisivel)
                     DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                           horarioMeta, precoMeta, posicao,
                                           "STOP GAIN DIA");

                  double pontosStopGainDia =
                     CalcularPontos(posicao, precoEntrada, precoMeta);
                  realizadoDiaSimulado += pontosStopGainDia;
                  RegistrarResultadoSimuladoTotal(pontosStopGainDia);
                  posicao = 0;
                  bloqueadoDiaSimulado = true;
                  stopGainBloqueouDiaSimulado = true;
               }
            }
         }
      }

      int sinal = (cruzouCima ? 1 : (cruzouBaixo ? -1 : 0));

      if(dentroHorario && !bloqueadoDiaSimulado &&
         (spreadOk || aguardandoCruzamentoSimulado) &&
         sinal != 0 && sinal != posicao)
      {
         if(posicao != 0)
         {
            double pontosCruzamento = CalcularPontos(posicao, precoEntrada,
                                                     precoCruzamento);
            if(estaVisivel)
               DesenharSaidaSimulada(sequencia, horarioEntrada, precoEntrada,
                                     horarioCruzamento, precoCruzamento,
                                     posicao, "CRUZAMENTO");
            realizadoDiaSimulado += pontosCruzamento;
            RegistrarResultadoSimuladoTotal(pontosCruzamento);
            posicao = 0;
            aguardandoCruzamentoSimulado = false;

            if(InpStopLossDiarioPontos > 0.0 &&
               realizadoDiaSimulado <= -InpStopLossDiarioPontos)
            {
               bloqueadoDiaSimulado = true;
               stopLossBloqueouDiaSimulado = true;
            }
            else if(InpStopGainDiarioPontos > 0.0 &&
                    realizadoDiaSimulado >= InpStopGainDiarioPontos)
            {
               bloqueadoDiaSimulado = true;
               stopGainBloqueouDiaSimulado = true;
            }
         }

         // Se o proprio fechamento do cruzamento completou a meta, a operacao
         // inversa nao e aberta.
         if(!bloqueadoDiaSimulado)
         {
            sequencia++;
            entradasSimuladasTotais++;
            posicao = sinal;
            precoEntrada = precoCruzamento;
            horarioEntrada = horarioCruzamento;

            if(estaVisivel)
            {
               DesenharEntradaSimulada(sequencia, horarioEntrada,
                                       precoEntrada, posicao);
               entradasSimuladasVisiveis++;
            }
         }
      }

      resultadoDiaSimuladoPontos = realizadoDiaSimulado;
      resultadoAbertoSimuladoPontos = 0.0;
      if(posicao != 0)
      {
         resultadoAbertoSimuladoPontos =
            CalcularPontos(posicao, precoEntrada, taxas[shift].close);
         resultadoDiaSimuladoPontos += resultadoAbertoSimuladoPontos;
      }
      stopGainDiaSimuladoAtingido = stopGainBloqueouDiaSimulado;
      stopLossDiaSimuladoAtingido = stopLossBloqueouDiaSimulado;
      stopGainSimuladoAguardandoCruzamento = aguardandoCruzamentoSimulado;
      posicaoSimuladaAtual = posicao;
      precoEntradaSimuladaAtual = precoEntrada;
      resultadoRealizadoDiaSimuladoPontos = realizadoDiaSimulado;
      RegistrarResultadoDoDiaSimulado(chaveBarra,
                                      resultadoDiaSimuladoPontos);
   }

   objetosSimulacaoPresentes = true;
   simulacaoTotalCalculada = true;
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
      return (atual >= inicio && atual < fim);
   return (atual >= inicio || atual < fim);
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
   color corResultado = (pontos > 0.0 ? clrLimeGreen
                                      : (pontos < 0.0 ? clrRed : clrSilver));
   string pontosFormatados = FormatarPontos(pontos, true);

   saidasSimuladasVisiveis++;
   saldoSimuladoPontos += pontos;
   if(pontos >= 0.0)
      ganhosSimuladosPontos += pontos;
   else
      perdasSimuladasPontos += MathAbs(pontos);

   ObjectCreate(0, base, OBJ_ARROW, 0, horarioSaida, precoSaida);
   ObjectSetInteger(0, base, OBJPROP_ARROWCODE, 251);
   ObjectSetInteger(0, base, OBJPROP_COLOR, clrGold);
   ObjectSetInteger(0, base, OBJPROP_WIDTH, 2);
   ObjectSetString(0, base, OBJPROP_TOOLTIP,
                   "SIM SAIDA " + motivo + " | " +
                   pontosFormatados);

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
   ObjectSetString(0, nomeResultado, OBJPROP_TEXT, pontosFormatados);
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
   ganhosSimuladosPontos = 0.0;
   perdasSimuladasPontos = 0.0;
   saldoSimuladoPontos = 0.0;
}

//+------------------------------------------------------------------+
//| Cria somente a seta no ponto exato da negociacao                  |
//+------------------------------------------------------------------+
void CriarMarcadorNegociacao(const ulong deal,
                             const datetime horario,
                             const double preco,
                             const ENUM_DEAL_TYPE tipo,
                             const ENUM_DEAL_ENTRY entrada,
                             const string rotulo)
{
   string id = StringFormat("%I64u", deal);
   string nomeSeta = "surfista_020_deal_" + id;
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

   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Remove rotulos visiveis deixados pelas versoes anteriores         |
//+------------------------------------------------------------------+
void RemoverTextosOperacoesAntigas()
{
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string nome = ObjectName(0, i, -1, -1);
      if(StringFind(nome, "surfista_") == 0 &&
         StringFind(nome, "_texto") >= 0)
         ObjectDelete(0, nome);
   }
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
      double precoEntradaAtual = PositionGetDouble(POSITION_PRICE_OPEN);
      double resultadoAtualPontos = 0.0;
      MqlTick tickAtual;
      if(SymbolInfoTick(_Symbol, tickAtual))
      {
         double precoAtual = (tipo == POSITION_TYPE_BUY ? tickAtual.bid : tickAtual.ask);
         resultadoAtualPontos = CalcularPontos((tipo == POSITION_TYPE_BUY ? 1 : -1),
                                               precoEntradaAtual, precoAtual);
      }

      detalhesPosicao =
         "Ticket: " + StringFormat("%I64u", ticket) + "\n" +
         "Entrada: " + DoubleToString(precoEntradaAtual, _Digits) + "\n" +
         "Volume: " + DoubleToString(PositionGetDouble(POSITION_VOLUME), 2) + "\n" +
         "Resultado atual: " + FormatarPontos(resultadoAtualPontos, true) + "\n";
      break;
   }

   string estadoOrdens = "SIMULACAO (PARAMETRO ATIVO)";
   if(!InpModoSimulado)
   {
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
         !MQLInfoInteger(MQL_TRADE_ALLOWED))
         estadoOrdens = "SIMULACAO (BLOQUEADAS PELO MT5)";
      else
         estadoOrdens = "PRODUCAO REAL - ORDENS LIGADAS";
   }

   bool modoSimulado = ModoSimulacaoAtivo();
   datetime diaNoCentro = HorarioNoCentroDoGrafico();
   double resultadoDiaPainel = 0.0;
   if(modoSimulado)
      resultadoDiaPainel = ResultadoSimuladoDoDiaNoCentro();
   else
   {
      resultadoDiaPainel = CalcularPontosRealizadosNoDia(diaNoCentro);
      if(ChaveData(diaNoCentro) == ChaveData(TimeCurrent()))
         resultadoDiaPainel += ResultadoFlutuantePontosEA();
   }
   string primeiraLinha = (modoSimulado
                           ? "Resultado do dia: " +
                             FormatarPontos(resultadoDiaPainel, true) +
                             " (Total: " +
                             FormatarPontos(TotalSimuladoDoMesNoCentro(),
                                            true) + ")\n"
                           : "Resultado do dia: " +
                             FormatarPontos(resultadoDiaPainel, true) + "\n");

   string resumoResultados;
   if(modoSimulado)
   {
      resumoResultados =
         "GANHOS TOTAIS: " +
         FormatarPontos(ganhosSimuladosTotaisPontos, true) + "\n" +
         "PERDAS TOTAIS: " +
         FormatarPontos(-perdasSimuladasTotaisPontos, false) + "\n" +
         "Entradas simuladas totais: " +
         IntegerToString(entradasSimuladasTotais) + "\n" +
         "Operacoes simuladas encerradas: " +
         IntegerToString(saidasSimuladasTotais) + "\n";
   }
   else
   {
      resumoResultados =
         "=== ACUMULADO REAL ===\n" +
         "TOTAL ACUMULADO: " + FormatarPontos(saldoRealPontos, true) + "\n" +
         "GANHOS: " + FormatarPontos(ganhosReaisPontos, true) + "\n" +
         "PERDAS: " + FormatarPontos(-perdasReaisPontos, false) + "\n" +
         "Operacoes reais encerradas: " + IntegerToString(saidasReais) + "\n" +
         "Base: historico deste ativo e magic number\n";
   }

   bool diaCentralAtual = (ChaveData(diaNoCentro) == ChaveData(TimeCurrent()));
   bool perdaDiariaAtingida =
      (diaCentralAtual
       ? (modoSimulado ? stopLossDiaSimuladoAtingido
                       : stopLossDiarioAtingido)
       : (InpStopLossDiarioPontos > 0.0 &&
          resultadoDiaPainel <= -InpStopLossDiarioPontos));
   string resumoStopLoss;
   if(InpStopLossDiarioPontos <= 0.0)
      resumoStopLoss = "Stop loss diario: DESLIGADO\n";
   else
      resumoStopLoss =
         "Stop loss diario: " +
         FormatarPontos(InpStopLossDiarioPontos, false) + "\n" +
         "Stop loss: " +
         (perdaDiariaAtingida ? "ATINGIDO - BLOQUEADO" : "ATIVO") + "\n";

   string resumoStopGain;
   if(InpStopGainDiarioPontos <= 0.0)
   {
      resumoStopGain = "Stop gain diario: DESLIGADO\n";
   }
   else
   {
      bool metaAtingida = false;
      bool aguardandoCruzamento = false;
      if(diaCentralAtual)
      {
         metaAtingida = (modoSimulado ? stopGainDiaSimuladoAtingido
                                      : stopGainDiarioAtingido);
         aguardandoCruzamento =
            (modoSimulado ? stopGainSimuladoAguardandoCruzamento
                          : aguardandoCruzamentoStopGain);
      }
      else
         metaAtingida = (resultadoDiaPainel >= InpStopGainDiarioPontos);

      double restante = MathMax(InpStopGainDiarioPontos - resultadoDiaPainel, 0.0);
      string estadoStopGain = "ATIVO";
      if(metaAtingida)
         estadoStopGain = "ATINGIDO - BLOQUEADO";
      else if(aguardandoCruzamento)
         estadoStopGain = "META TOCADA - AGUARDANDO CRUZAMENTO";

      resumoStopGain =
         "Stop gain diario: " +
         FormatarPontos(InpStopGainDiarioPontos, false) + "\n" +
         "Excecao para aguardar cruzamento: operacao acima de " +
         FormatarPontos(InpLucroParaAguardarCruzamento, false) + "\n" +
         "Restante para a meta: " + FormatarPontos(restante, false) + "\n" +
         "Stop gain: " + estadoStopGain + "\n";
   }

   Comment(primeiraLinha,
            "Surfista 020 - Tillson T3 M5\n",
            "Sessao: ", StringFormat("%02d:%02d - %02d:%02d",
                                       InpHoraInicio, InpMinutoInicio,
                                       InpHoraFim, InpMinutoFim), "\n",
            resumoStopLoss,
            resumoStopGain,
            resumoResultados,
           "T3 rapida (", InpPeriodoRapido, "): ",
           DoubleToString(t3Rapida, _Digits), "\n",
           "T3 lenta (", InpPeriodoLento, "): ",
           DoubleToString(t3Lenta, _Digits), "\n",
           "Fatores rapida/lenta: ", DoubleToString(InpFatorRapido, 2),
           " / ", DoubleToString(InpFatorLento, 2), "\n",
           "Posicao: ", posicao, "\n",
           detalhesPosicao,
           "Estado: ", estado, "\n",
           "Ordens: ", estadoOrdens);
}
