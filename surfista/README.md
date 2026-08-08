# Robô Tillson T3 M5 para MetaTrader 5

O projeto contém versões preservadas do Expert Advisor baseado em duas médias
Tillson T3. A versão atual é a `surfista_002`.

## Visualização da versão 002

- A curva T3 rápida (período 3/fator 0,50) aparece em azul.
- A curva T3 lenta (período 5/fator 0,50) aparece em laranja/vermelho.
- Uma entrada comprada recebe seta e texto verdes.
- Uma entrada vendida recebe seta e texto vermelhos.
- Uma saída recebe um marcador dourado, incluindo saídas por stop ou alvo.
- O painel informa posição, ticket, preço de entrada, volume, stop, alvo,
  resultado atual e se as ordens estão efetivamente liberadas pelo MT5.

O indicador auxiliar `surfista_002_curvas` precisa estar instalado em
`MQL5/Indicators`. O robô usa diretamente os buffers dessas curvas para tomar a
decisão; portanto, o que aparece no gráfico é a referência exata do sinal.

## Regras padrão

- Timeframe do sinal: **M5**. A versão 002 deve ser colocada em um gráfico M5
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
2. Copie `surfista_002.mq5` e `surfista_002.ex5` para `MQL5/Experts`.
3. Copie `surfista_002_curvas.mq5` e `surfista_002_curvas.ex5` para
   `MQL5/Indicators`.
4. No Navegador do MT5, clique em **Atualizar** se os arquivos ainda não
   aparecerem.
5. Arraste `surfista_002` para um gráfico M5 do ativo.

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
