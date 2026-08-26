# Robô Tillson T3 M5 para MetaTrader 5

O projeto contém versões preservadas do Expert Advisor baseado em duas médias
Tillson T3. A versão atual é a `surfista_024`.

## Cruzamento intrabar limitado por vela na versão 024

- O EA monitora o cruzamento das duas Tillson a cada tick da vela em formação.
- A entrada ou inversão ocorre imediatamente quando o cruzamento é detectado,
  sem aguardar a abertura da vela seguinte.
- Depois de executar uma entrada ou inversão, o EA continua monitorando as
  curvas, mas não executa outra operação dentro da mesma vela M5.
- Na vela M5 seguinte, uma nova entrada ou inversão volta a ser permitida assim
  que ocorrer outro cruzamento.
- Permanecem os períodos 3 e 5, fatores `0,70`, `PRICE_CLOSE`, produção real e
  os controles de horário e limites diários da versão anterior.

## Fatores Tillson 0,70 na versão 023

- A T3 rápida mantém período 3 e passa a usar fator `0,70`.
- A T3 lenta mantém período 5 e passa a usar fator `0,70`.
- As entradas e inversões continuam sendo avaliadas somente no primeiro tick
  de cada nova vela M5, com no máximo uma operação por vela.
- O EA continua reutilizando `surfista_003_curvas`, que recebe os novos fatores
  como parâmetros e desenha as mesmas curvas usadas para os sinais.

## Operações somente na abertura da vela na versão 022

- As Tillson continuam sendo calculadas com `PRICE_CLOSE`, mas o EA avalia o
  lado das curvas somente no primeiro tick de cada nova vela M5.
- Cada vela permite no máximo uma entrada ou inversão. Cruzamentos que ocorram
  durante os demais ticks da mesma vela são ignorados para fins de ordem.
- Na primeira abertura de vela processada dentro da sessão, o EA apenas
  registra o lado atual e aguarda um novo cruzamento em uma abertura posterior.
- Os controles de horário, stop diário e permissões continuam sendo avaliados
  normalmente.
- A versão permanece exclusivamente em produção real e reutiliza
  `surfista_003_curvas`.

## Primeiro cruzamento e somente produção na versão 021

- Às 09:05, o EA apenas registra o lado atual das Tillson e aguarda um novo
  cruzamento. A primeira operação do dia só é aberta nesse cruzamento.
- A simulação foi totalmente desativada e o parâmetro de modo simulado foi
  removido.
- Não existe fallback para simulação: se Algo Trading ou as permissões do MT5
  estiverem bloqueados, o EA não opera e informa o bloqueio no painel.
- Com as permissões liberadas, todas as entradas e saídas são operações reais
  na conta conectada.
- A versão reutiliza `surfista_003_curvas`.

## Produção real padrão da versão 020

- `InpModoSimulado` passou a vir desligado (`false`) por padrão.
- Com Algo Trading e as permissões do MT5 liberadas, o EA envia ordens reais
  para a conta conectada.
- Se o MT5 bloquear a negociação algorítmica, o EA volta automaticamente ao
  modo simulado porque não pode enviar ordens.
- O usuário pode reativar a simulação mudando `InpModoSimulado` para `true`.
- A versão reutiliza `surfista_003_curvas`.

## Total mensal simulado da versão 019

- O valor entre parênteses na primeira linha passou a representar o total do
  mês da vela central do gráfico.
- `Resultado do dia` continua mostrando somente o resultado completo do dia
  central.
- Ao deslocar o centro para outro mês, `(Total: x pts)` passa a mostrar a soma
  de todos os dias simulados daquele novo mês.
- O mês atual inclui o resultado da operação simulada ainda aberta.
- Em produção real, o campo `Total` continua oculto.
- A versão reutiliza `surfista_003_curvas`.

## Resultado do dia central na versão 018

- No modo simulado, `Resultado do dia` corresponde à data da vela posicionada
  no centro da área visível do gráfico.
- O valor representa o resultado completo daquele dia dentro da única
  simulação total, não apenas as operações atualmente visíveis.
- Ao deslocar o gráfico para outro dia, o resultado diário muda para o novo dia
  central. Movimentos e zoom que mantenham o mesmo dia central não mudam o
  valor.
- `Total` permanece único e soma todos os dias do histórico simulado.
- Em produção, o resultado real também acompanha o dia central, sem exibir
  `Total`.
- A versão reutiliza `surfista_003_curvas`.

## Simulação total independente do gráfico na versão 017

- Existe uma única simulação, percorrendo todo o histórico M5 disponível até a
  vela atual.
- A posição e o zoom do gráfico determinam somente quais setas e linhas são
  desenhadas; não determinam mais os resultados do painel.
- `Resultado do dia` representa sempre o dia atual da simulação completa.
- `Total` soma todos os dias simulados e inclui o resultado da operação ainda
  aberta.
- Ganhos, perdas, entradas e operações encerradas exibidos no painel também são
  totais, não apenas os objetos visíveis.
- A versão reutiliza `surfista_003_curvas`.

## Modo simulado explícito e totais da versão 016

- O novo parâmetro `InpModoSimulado` fica ligado (`true`) por padrão.
- Com `true`, o EA não envia ordens reais. Com `false`, opera em produção
  somente se a negociação algorítmica também estiver liberada no MT5.
- Quando o MT5 bloquear ordens, o EA permanece em simulação mesmo que o
  parâmetro esteja configurado para produção.
- A primeira linha usa `Resultado do dia: x pts` nos dois modos, sem escrever
  “real” ou “simulado”.
- Somente na simulação aparece `(Total: x pts)`, representando a soma de todos
  os dias percorridos pela reconstrução, incluindo a operação simulada aberta.
- A versão reutiliza `surfista_003_curvas`.

## Stop loss diário da versão 015

- O stop loss diário padrão passou de 1.000 para 2.000 pontos.
- O EA encerra a posição e bloqueia novas entradas quando o resultado diário,
  incluindo a posição aberta, chega a -2.000 pontos.
- As demais regras da versão 014 permanecem inalteradas.
- A versão reutiliza `surfista_003_curvas`.

## Stop loss diário da versão 014

- O stop loss diário padrão passou de 500 para 1.000 pontos.
- O EA encerra a posição e bloqueia novas entradas quando o resultado diário,
  incluindo a posição aberta, chega a -1.000 pontos.
- As demais regras da versão 013 permanecem inalteradas.
- A versão reutiliza `surfista_003_curvas`.

## Stop loss diário e primeira linha da versão 013

- O stop loss diário padrão é de 500 pontos, configurado em
  `InpStopLossDiarioPontos`.
- O resultado diário considera as operações encerradas no dia mais a posição
  aberta. Ao chegar a -500 pontos, fecha a posição e bloqueia novas entradas
  até o próximo dia do servidor.
- O stop loss tem prioridade sobre a espera pelo cruzamento da exceção do stop
  gain.
- A primeira linha do painel é sempre o resultado do dia. No modo real aparece
  `Resultado do dia: x pts`.
- Na simulação aparece
  `Resultado simulado do dia: x pts (Total: x pts)`. O campo `Total` é o saldo
  líquido geral de todas as operações percorridas pela reconstrução simulada.
- A simulação histórica aplica o mesmo stop loss e considera primeiro a perda
  quando máxima e mínima da mesma vela permitiriam tocar os dois limites.
- A versão reutiliza `surfista_003_curvas`.

## Entrada inicial da versão 012

- No primeiro tick dentro da sessão, a partir de 09:05, se o EA estiver sem
  posição, ele entra imediatamente conforme o lado atual das Tillson.
- Tillson rápida acima da lenta gera compra; rápida abaixo da lenta gera venda.
- Se o spread ou uma posição de outro magic impedir a entrada, o EA tenta
  novamente nos ticks seguintes enquanto permanecer sem posição.
- Depois da entrada inicial, os cruzamentos continuam fechando e invertendo a
  posição conforme as regras já existentes.
- A simulação histórica também faz a entrada na abertura da sessão. Como o
  histórico OHLC não possui o primeiro tick, utiliza o último lado fechado das
  Tillson como aproximação.
- A versão reutiliza `surfista_003_curvas`.

## Exceção do stop gain da versão 011

- A meta diária continua em 1.000 pontos.
- Ao tocar a meta, se a operação aberta estiver com mais de 500 pontos de
  lucro, o EA mantém essa operação e aguarda o próximo cruzamento das Tillson.
- A espera fica registrada até o cruzamento, mesmo que a operação devolva parte
  do lucro nesse intervalo.
- No cruzamento, a operação é fechada. Se o resultado realizado do dia ainda
  for de pelo menos 1.000 pontos, o EA encerra o dia e não abre a inversão.
- Se o resultado realizado tiver caído para menos de 1.000 pontos, a inversão é
  aberta normalmente.
- O limite de 500 pontos pode ser ajustado por
  `InpLucroParaAguardarCruzamento`. A simulação visual segue a mesma regra.
- A versão reutiliza `surfista_003_curvas`.

## Stop gain diário da versão 010

- A meta diária padrão é de 1.000 pontos, configurada em
  `InpStopGainDiarioPontos`.
- O resultado diário soma as operações encerradas hoje com os pontos da posição
  atualmente aberta, sempre para o ativo e magic number do EA.
- Ao tocar 1.000 pontos, o EA fecha imediatamente a posição e bloqueia novas
  entradas até a mudança do dia no horário do servidor da corretora.
- Se o fechamento feito por um cruzamento completar a meta, a posição contrária
  não é aberta.
- O painel mostra a meta, o resultado do dia, os pontos restantes e se o stop
  gain está ativo ou já bloqueou as operações.
- A simulação visual também aplica o limite diário; com dados OHLC, o toque é
  aproximado pela máxima ou mínima da vela.
- O valor `0` desliga o stop gain diário. A versão continua reutilizando
  `surfista_003_curvas`.

## Sessão diária da versão 009

- A sessão padrão começa às 09:05 e termina às 18:00, usando o horário do
  servidor da corretora.
- Às 09:05 o EA apenas registra o lado atual das Tillson e aguarda um novo
  cruzamento; não abre uma posição imediatamente.
- Depois da primeira entrada, cada cruzamento fecha a posição e abre a contrária
  no mesmo tick.
- No primeiro tick a partir das 18:00, a posição é encerrada e o EA aguarda a
  sessão seguinte.
- A linha `=== ACUMULADO VISIVEL ===` foi retirada do painel; total, ganhos e
  perdas continuam visíveis.
- A versão reutiliza `surfista_003_curvas`.

## Somente inversão Tillson na versão 008

- Stop-loss, take-profit e trailing stop foram retirados do EA.
- As novas ordens são enviadas sem SL e sem TP.
- A simulação não encerra mais operações por stop ou alvo.
- O fechamento automático fora do horário também foi retirado.
- Depois da primeira entrada, o EA fecha a posição somente quando as Tillson
  cruzam e abre a posição contrária no mesmo tick.
- A versão continua reutilizando `surfista_003_curvas`.

Uma posição aberta anteriormente pela versão 007 pode continuar com SL/TP já
registrados no servidor da corretora. Esses níveis precisam ser retirados ou a
posição anterior deve ser encerrada antes de iniciar a versão 008.

## Cruzamento em tempo real da versão 007

- As curvas são comparadas a cada tick da vela M5 atual.
- O EA não espera o fechamento da vela nem a abertura da vela seguinte.
- Quando a T3 rápida cruza para o outro lado, a posição existente é fechada e
  uma nova posição contrária é aberta imediatamente.
- Ao iniciar, o EA apenas registra de que lado as curvas estão e aguarda o
  primeiro cruzamento novo; ele não abre uma posição retroativa.
- Na simulação histórica, que não possui a sequência de ticks, o cruzamento é
  aproximado pelo fechamento da própria vela em que as linhas mudam de lado.
- A versão continua reutilizando `surfista_003_curvas`.

## Acumulado em pontos da versão 006

- O valor central das linhas passou de moeda para pontos do ativo.
- O resultado da posição aberta também é mostrado em pontos.
- O painel exibe `TOTAL ACUMULADO` logo abaixo do título, antes das médias.
- Ganhos, perdas e total acumulado são apresentados em pontos tanto na
  simulação visível quanto no histórico real do símbolo e magic number.
- A versão continua reutilizando `surfista_003_curvas`.

## Visual limpo da versão 005

A versão 005 mantém as setas de entrada e saída, as linhas pontilhadas e o valor
financeiro central em verde ou vermelho. Os textos visíveis `SIM COMPRA`,
`SIM VENDA` e `SIM SAÍDA` foram removidos. Ao iniciar, o EA também apaga esses
rótulos deixados pelas versões anteriores, sem remover os valores financeiros
centrais nem o painel de acompanhamento.

Ela continua reutilizando `surfista_003_curvas`.

## Resultados visuais da versão 004

- Cada entrada e saída continua identificada no gráfico.
- A linha pontilhada liga a entrada à respectiva saída.
- O valor financeiro fica no meio da linha: verde para ganho e vermelho para
  perda, usando a moeda da conta e o lote configurado.
- No modo simulado, o painel soma operações encerradas, ganhos, perdas e saldo
  do trecho visível.
- No modo real, o painel apresenta os mesmos totais para o histórico do símbolo
  e magic number do EA, incluindo lucro, swap, comissão e taxas registradas.
- A versão 004 reutiliza `surfista_003_curvas`; nenhum novo indicador foi
  gerado.

## Simulação visual da versão 003

Quando `InpExecutarOrdens` estiver desligado — ou quando o MT5 bloquear a
negociação algorítmica — o EA entra automaticamente em **SIMULAÇÃO VISUAL**.
Ele percorre cronologicamente o trecho visível do gráfico e desenha:

- `SIM COMPRA` e `SIM VENDA` na abertura posterior ao cruzamento confirmado;
- `SIM SAÍDA CRUZAMENTO` quando ocorre uma inversão;
- `SIM SAÍDA STOP` ou `SIM SAÍDA ALVO` quando a máxima/mínima histórica toca o
  nível correspondente;
- uma linha pontilhada ligando cada entrada à saída, verde quando positiva e
  vermelha quando negativa.

A simulação é refeita automaticamente ao rolar ou ampliar o gráfico. Ela também
respeita o filtro de horário, o fechamento fora do horário, o spread histórico
disponível e a opção de inversão. Se stop e alvo forem tocados na mesma vela, o
stop é considerado primeiro, por segurança. O trailing stop não é reconstruído
na simulação visual, pois uma vela OHLC não informa a sequência dos ticks.

## Curvas e operações reais

- A curva T3 rápida (período 3/fator 0,50) aparece em azul.
- A curva T3 lenta (período 5/fator 0,50) aparece em laranja/vermelho.
- Uma entrada comprada recebe seta e texto verdes.
- Uma entrada vendida recebe seta e texto vermelhos.
- Uma saída recebe um marcador dourado, incluindo saídas por stop ou alvo.
- O painel informa posição, ticket, preço de entrada, volume, stop, alvo,
  resultado atual e se as ordens estão efetivamente liberadas pelo MT5.

O indicador auxiliar `surfista_003_curvas` precisa estar instalado em
`MQL5/Indicators`. O robô usa diretamente os buffers dessas curvas para tomar a
decisão; portanto, o que aparece no gráfico é a referência exata do sinal.
As próximas versões do EA reutilizarão esse indicador enquanto o cálculo das
curvas permanecer compatível; não será criado um novo arquivo de curvas para
cada versão do robô.

## Regras padrão

- Timeframe do sinal: **M5**. A versão 003 deve ser colocada em um gráfico M5
  para que as curvas e os sinais fiquem sincronizados.
- T3 rápida: período 3 e fator 0,50.
- T3 lenta: período 5 e fator 0,50.
- Compra: a T3 rápida cruza a T3 lenta para cima.
- Venda: a T3 rápida cruza a T3 lenta para baixo.
- O cruzamento é confirmado somente após o fechamento da vela.
- Por padrão, a posição é fechada e invertida no cruzamento contrário.
- Stop-loss padrão: 300 pontos do MT5.
- Take-profit padrão: 600 pontos do MT5.
- Trailing stop e filtro de horário ficam desligados por padrão.
- A execução de ordens começa **desligada** por segurança.

> No MT5, "pontos" significa unidades de `_Point`. Por exemplo, em um ativo
> Forex com cinco casas decimais, 100 pontos normalmente correspondem a 10 pips.
> Ajuste stop, alvo, lote e spread ao ativo e à corretora antes de operar.

## Instalação

1. Abra o MT5 e selecione **Arquivo > Abrir Pasta de Dados**.
2. Copie `surfista_003.mq5` e `surfista_003.ex5` para `MQL5/Experts`.
3. Copie `surfista_003_curvas.mq5` e `surfista_003_curvas.ex5` para
   `MQL5/Indicators`.
4. No Navegador do MT5, clique em **Atualizar** se os arquivos ainda não
   aparecerem.
5. Arraste `surfista_003` para um gráfico M5 do ativo.

## Teste

No Strategy Tester, selecione o EA e o ativo desejado. Use o período M5 e o
modelo de ticks reais quando estiver disponível. Defina
`InpExecutarOrdens = true`; sem isso o EA apenas mostra os sinais no painel.

Faça backtest, teste fora da amostra e conta demo antes de considerar uma conta
real. Resultado passado não garante resultado futuro.

## Versionamento e entrega

As versões seguem os nomes `surfista_001`, `surfista_002` e assim por diante,
sempre preservando as anteriores. Os arquivos `.mq5` e `.ex5` de cada versão
também são copiados para a pasta `MQL5/Experts` da instalação local do
MetaTrader 5.
