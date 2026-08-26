# Convenções do projeto Surfista

- Nomeie cada nova versão como `surfista_NNN`, usando três dígitos e o próximo
  número livre: `surfista_001`, `surfista_002`, `surfista_003` e assim por diante.
- Preserve versões anteriores; não sobrescreva um número já entregue.
- Quando o MetaEditor estiver disponível, compile o arquivo `.mq5` e somente
  considere a entrega concluída após obter zero erros de compilação.
- Mantenha o `.mq5` e o `.ex5` na pasta do projeto e copie os dois arquivos da
  mesma versão para:
  `C:\Users\mauri\AppData\Roaming\MetaQuotes\Terminal\FB9A56D617EDDDFE29EE54EBEFFE96C1\MQL5\Experts`.
- Confirme que os arquivos do projeto e os arquivos instalados possuem os mesmos
  hashes.
- Não gere uma nova versão do indicador de curvas a cada nova versão do EA.
  Reutilize `surfista_003_curvas` enquanto o cálculo, os parâmetros e o contrato
  dos buffers continuarem compatíveis.
- Crie e compile outro indicador auxiliar somente quando houver mudança real nas
  curvas ou nos buffers. Nesse caso, copie seus arquivos `.mq5`/`.ex5` para
  `MQL5/Indicators` e atualize o EA para usar o novo nome.
