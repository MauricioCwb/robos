# Cruzamento9x20

Estrategia nativa para o Profit baseada no cruzamento/comparacao de duas medias:

- Media rapida: `MediaExp(9, Close)`
- Media lenta: `Media(20, Close)`

## Arquivo atual

Use o conteudo de `Cruzamento9x20.ntsl` no Editor de Estrategias do Profit.

Versao atual documentada no arquivo: `0003`.

## Regra operacional atual

- Compra quando a media rapida cruza ou fica acima da media lenta, respeitando a distancia minima interna entre medias.
- Venda quando a media rapida cruza ou fica abaixo da media lenta, respeitando a distancia minima interna entre medias.
- A decisao usa candle fechado: compara `[1]` contra `[2]`.
- O robo aguarda o primeiro cruzamento antes de iniciar operacoes.
- Se for encerrado por alvo ou stop, aguarda sinal contrario antes de operar novamente.
- No horario de fechamento, cancela ordens pendentes e fecha posicao.

## Saidas atuais

- `InpParadaPontos(100.0)`: alvo/parada de ganho em 100 pontos.
- `InpUsarParadaReal(true)`: envia ordem limite real para alvo.
- `InpStopMaximoPontos(100.0)`: stop maximo em 100 pontos.
- `InpUsarStopReal(true)`: envia ordem stop real.
- `InpHorarioInicio(950)`: horario minimo para iniciar operacoes.
- `InpHorarioFechamento(1820)`: horario de encerramento.

## Controle de versoes

Os arquivos `.zip` devem ser ignorados e nao devem ser atualizados daqui para frente.

Sempre que `Cruzamento9x20.ntsl` for alterado:

1. Manter `Cruzamento9x20.ntsl` como a versao atual na raiz do projeto.
2. Criar uma copia versionada da versao nova em `Old`, usando o proximo numero sequencial:
   - `0002-Cruzamento9x20.ntsl`
   - `0003-Cruzamento9x20.ntsl`
   - `0004-Cruzamento9x20.ntsl`
3. Atualizar este `ReadMe.md` com tudo que mudou entre uma versao e outra.
4. Atualizar o cabecalho de `Cruzamento9x20.ntsl` com a versao atual e o resumo do que foi feito.
5. Copiar a versao atual de `Cruzamento9x20.ntsl` para o arquivo `.src` usado pelo Profit para editar a estrategia.
6. Com o Profit fechado, ou depois de fechar e reabrir a aba da estrategia, recompilar/salvar a estrategia no Editor do Profit para que o `.stg` associado seja atualizado pelo proprio Profit.

Diretorio correto do Profit para esta estrategia:

`C:\Users\mauri\AppData\Roaming\Nelogica\Profit_Claudia\Profile\87d8ab017ae6f401feec6b4735bcaee4\Strategy`

Arquivo de destino operacional:

`C:\Users\mauri\AppData\Roaming\Nelogica\Profit_Claudia\Profile\87d8ab017ae6f401feec6b4735bcaee4\Strategy\Cruzamento9x20.src`

Observacao: o Editor de Estrategias do Profit armazena esta estrategia como `.src` e tambem mantem um `.stg` associado. Atualizar automaticamente apenas o `.src`; o `.stg` deve ser gerenciado/recompilado pelo proprio Profit. Se a estrategia ja estiver aberta no Profit, o editor pode continuar exibindo a versao antiga carregada em memoria ate fechar/reabrir a aba ou recompilar.

## Historico

### 0003 - 2026-06-02

- Normalizados os finais de linha de `Cruzamento9x20.ntsl` para `CRLF`, formato Windows.
- Correcao feita porque o Editor de Estrategias do Profit colou/interpretou o codigo sem respeitar as quebras de linha quando o arquivo estava majoritariamente em `LF`.
- Mantida a logica operacional da versao `0002` sem alteracoes.
- Guardada copia anterior da versao `0002` em `Old\0002-before-crlf-fix-Cruzamento9x20.ntsl`.

### Protocolo - 2026-06-02

- Adicionado ao fluxo de versao o passo de copiar `Cruzamento9x20.ntsl` para o arquivo usado pelo Profit para rodar/editar a estrategia.
- Corrigido o destino operacional para `C:\Users\mauri\AppData\Roaming\Nelogica\Profit_Claudia\Profile\87d8ab017ae6f401feec6b4735bcaee4\Strategy\Cruzamento9x20.src`.
- Removida a copia criada anteriormente no diretorio incorreto `C:\Users\mauri\AppData\Roaming\Nelogica\Profit_Claudia\strategy\Cruzamento9x20.ntsl`.
- Guardada uma copia do `Cruzamento9x20.src` original do Profit em `Old\Profit-original-2026-06-02-Cruzamento9x20.src`.
- Copiada a versao atual de `Cruzamento9x20.ntsl` para o destino operacional correto do Profit.
- Registrado que o Profit pode manter a estrategia antiga em memoria e que o `.stg` precisa ser atualizado por recompilacao/salvamento dentro do Editor.

### 0002 - 2026-06-02

- Formalizado o controle manual de versoes usando este `ReadMe.md` e a pasta `Old`.
- Restaurado `Cruzamento9x20.ntsl` como arquivo principal na raiz do projeto.
- Guardada a versao `0001-Cruzamento9x20.ntsl` em `Old`.
- Mantida a configuracao atual com alvo de 100 pontos por ordem limite real.
- Mantida a configuracao atual com stop maximo de 100 pontos por ordem stop real.
- Mantida a regra de bloquear novas entradas apos alvo ou stop ate aparecer sinal contrario.
- Definido que arquivos `.zip` nao devem mais ser usados como controle de versao.

### 0001 - 2026-06-02

- Conversao operacional da estrategia Cruzamento9x20 para Profit/NTSL.
- Implementada media rapida `MediaExp(9, Close)` e media lenta `Media(20, Close)`.
- Implementada decisao por candle fechado usando `[1]` contra `[2]`.
- Implementado filtro de distancia minima interna entre medias.
- Implementada espera pelo primeiro cruzamento antes de iniciar operacoes.
- Implementada parada/alvo por pontos.
- Implementado stop maximo por pontos.
- Implementada opcao de alvo real por ordem limite.
- Implementada opcao de stop real por ordem stop.
- Implementado bloqueio apos encerramento por alvo ou stop ate sinal contrario.
- Implementado horario de inicio e horario de fechamento com cancelamento de ordens e fechamento de posicao.

## Observacao operacional

No painel de automacao do Profit, tambem e recomendavel configurar o intervalo de execucao e habilitar a zeragem no fim do periodo como segunda camada de protecao.
