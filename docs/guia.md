# Guia do Arqer DB

Este guia cobre tudo o que o app faz. Para instalar, atualizar ou resolver um problema, veja o [README](../README.md).

## Conexões

Na barra lateral, clique em **＋ Nova conexão** e preencha nome, host, porta, usuário e senha. Clique em **Testar** para conferir e depois em **Salvar**. Para mudar ou apagar uma conexão, use o **✎** na linha dela.

A barra lateral mostra uma árvore em camadas: **conexão → banco → Tabelas / Views**. A bolinha indica o estado (verde = conectado). Clique numa conexão desconectada para conectar, ou use o botão **⏻** para conectar e desconectar. Clicar num banco passa a usá-lo na aba atual; a seta ao lado só abre e fecha a lista. Clicar numa tabela abre os dados; ao passar o mouse aparecem **Estrutura** e **Índices**.

No terminal, `arqer -a` faz as mesmas perguntas, e `arqer --dbeaver` traz todas as conexões MySQL do DBeaver.

- **SSL:** é escolhido em cada conexão, pela caixa **Usar SSL**. Com ela desmarcada, o mycli roda com `--ssl-mode off`, porque os mycli novos dão erro com servidores sem SSL. Se o servidor exigir SSL, ou se um MySQL 8 der erro de autenticação, marque a caixa.
- **Senhas:** ficam no Gerenciador de Credenciais do Windows, nunca no arquivo nem na página. O arquivo `%USERPROFILE%\.myclirc` guarda só o endereço, e é o mesmo arquivo que o mycli usa.

## Escrever e executar

Escolha o banco no topo. Depois clique numa tabela à esquerda ou escreva as consultas no editor, separadas por ponto e vírgula.

- **Ctrl+Enter**, **F5** ou o botão **Executar** rodam o trecho selecionado. Sem seleção, rodam a consulta sob o cursor.
- **Ctrl+Shift+Enter** executa o script inteiro, e **Esc** cancela.
- **Linhas fora de uma consulta:** numa linha vazia ou de comentário entre consultas, o editor usa a consulta anterior. Com o cursor antes de todas, usa a primeira.
- **Recolher uma consulta longa:** clique na seta ao lado do número da primeira linha.
- **Scripts muito grandes:** acima de 300 mil caracteres, o recolhimento e o autocomplete ficam desligados para a digitação não travar. Os atalhos de execução continuam funcionando.
- **Procedures, funções, triggers e eventos:** declare um delimitador numa linha própria, como `DELIMITER $$`. Termine a definição com `$$` e volte ao padrão com `DELIMITER ;`, para que os pontos e vírgulas do corpo façam parte da definição. O mesmo vale para os blocos `BEGIN NOT ATOMIC` do MariaDB.

## Resultado

- **Filtrar:** digite no campo **filtrar resultado…**.
- **CSV:** o botão **CSV** exporta o que está na grade.
- **Vertical:** mostra um registro "em pé", como o `\G` do terminal.
- **Copiar um valor:** **Ctrl+clique** na célula.
- **Linhas máx.:** no topo, limita quantas linhas o app traz de cada consulta.

## Editar registros

Abra uma tabela pela lista à esquerda, ou execute um `SELECT *` de uma só tabela (pode ter `WHERE`, `ORDER BY` e `LIMIT`).

- **Alterar:** dê um duplo clique na célula ou clique em **Editar dados**. Digite o valor e tecle **Enter**. O botão **NULL** da célula grava um valor nulo.
- **Gravar:** **Salvar** aplica todas as alterações de uma vez, e **Descartar** desfaz tudo antes de gravar.
- **Copiar UPDATE:** leva o SQL das alterações pendentes para outro editor, com o banco, a tabela e a chave primária de cada linha.
- **Inserir:**
  - Clique em **＋ Linha**, tecle **Alt+Insert** ou dê um duplo clique no número de uma linha para inserir logo abaixo dela. Um duplo clique no espaço vazio abaixo da grade insere no fim.
  - Use **Tab** para passar de célula, e **NULL** ou **DEFAULT** quando a coluna aceitar.
  - Para gravar, clique em **Salvar** ou tecle **Ctrl+S** na grade.

A edição funciona em tabelas InnoDB com chave primária visível. Chaves primárias e colunas geradas são somente leitura. Se aparecer **Somente leitura** ou **Edição indisponível**, clique para ver o motivo.

Se alguém mudou o registro depois da sua consulta, o MySQL desfaz o lote inteiro e o app pede para recarregar a tabela.

## Chaves estrangeiras

Ao abrir uma tabela, ou ao executar um `SELECT` simples de uma só tabela (sem `JOIN`, `GROUP BY`, funções ou `AS`), as colunas que são chave estrangeira ganham o selo **FK** no cabeçalho. Passe o mouse no selo para ver a coluna referenciada e as regras `ON DELETE` e `ON UPDATE`.

- **Abrir o registro referenciado:** passe o mouse sobre o valor e clique no **↗**. O registro abre na própria aba, e **Ctrl+clique** no ↗ abre numa aba nova. Valores `NULL` não têm ↗.
- **Voltar:** **← Voltar** ou **Alt+←** voltam ao resultado de onde você veio, na mesma rolagem e linha. Dá para encadear vários saltos e voltar um por um.
- **Onde funciona:** também no modo **Vertical** e no painel do registro.
- **Alterações pendentes:** se houver, o salto pede confirmação antes de descartá-las.

## Índices

Clique no **≡** ao lado da tabela, na lista à esquerda. Abre uma aba com os índices (`SHOW INDEX`): nomes, ordem das colunas e unicidade.

Para criar um índice, clique em **Novo índice**, dê um nome e escolha as colunas. As setas mudam a ordem das colunas, e **Índice único** exige valores distintos. Clique em **Criar índice** para aplicar.

## Plano de execução

Tecle **Ctrl+E** para ver como o MySQL vai executar a seleção ou a consulta sob o cursor. O app usa `EXPLAIN FORMAT=JSON`, que **não executa** a consulta, por isso funciona também com `UPDATE`, `DELETE` e `INSERT … SELECT`.

- **Diagrama:**
  - Lê-se de baixo para cima.
  - Cada tabela é uma caixa colorida pelo tipo de acesso: azul (linha única), verde (busca por chave), laranja (faixa de índice) e vermelho (varredura completa).
  - Os JOINs são losangos, e a espessura das setas acompanha o número de linhas.
  - Para achar os pontos que mais pesam, troque **cor** para **% do custo**.
- **Diagnósticos:** os cartões no topo vão do problema mais grave ao mais leve. Apontam:
  - varredura completa, filesort, tabela temporária, subquery dependente e JOIN sem índice;
  - `OFFSET` grande, `LIKE '%…'` e estimativas "chutadas" pelo otimizador.

  Quando dá, sugerem o `CREATE INDEX` ou o `ANALYZE TABLE … UPDATE HISTOGRAM`. Confira os índices que já existem antes de criar.
- **Sugestões:**
  - **Reescritas:** quando o plano mostra um padrão conhecido, como uma subquery correlacionada ou um `YEAR(coluna)` no `WHERE`, aparece uma versão reescrita da consulta.
  - **Ordens de JOIN:** aparecem ordens alternativas para ler as tabelas.
  - **Medir:** como as estimativas do MySQL erram, o botão **⏱ Medir de verdade** executa as versões com `EXPLAIN ANALYZE` e compara o tempo real. Faz isso só para `SELECT` e só depois de você confirmar.
- **Detalhes:** clique num nó para ver o índice, as linhas, o custo e a condição. Dê um duplo clique para achar a tabela no editor.
- **Outras visões:** **Árvore**, **Tabela** (o `EXPLAIN` tradicional) e **JSON**. O botão **⤓** salva o diagrama em SVG.
- **Navegar:** roda do mouse dá zoom, arrastar move, e **F** ajusta à tela.

Todas as regras e os limites estão em [plano-de-execucao.md](plano-de-execucao.md).

## Abas e histórico

Cada aba guarda sua conexão, seu banco e seu SQL. Ao fechar o app ou reiniciar o PC, tudo volta como estava.

- **Abas:** **Ctrl+T** abre e **Ctrl+W** fecha. **Ctrl+Shift+T** reabre a última fechada.
- **Trocar de aba:** **Ctrl+Tab**, ou **Ctrl+1…9**.
- **Histórico:** **Alt+H**, ou o botão **Histórico**, mostra as consultas executadas.

## Todos os atalhos

| Atalho | O que faz |
|---|---|
| **Ctrl+Enter** ou **F5** | executa a seleção ou a consulta sob o cursor |
| **Ctrl+Shift+Enter** | executa o script inteiro |
| **Esc** | cancela a execução |
| **Ctrl+E** | plano de execução, sem executar |
| **Ctrl+Espaço** | sugestões de tabela e coluna |
| **Ctrl+Shift+F** | formata o SQL (desfaz com Ctrl+Z) |
| **Ctrl+/** | comenta ou descomenta a linha |
| **Ctrl+T** ou **Alt+N** | abre uma aba |
| **Ctrl+W** ou **Alt+W** | fecha a aba |
| **Ctrl+Shift+T** | reabre a última aba fechada |
| **Ctrl+Tab** e **Ctrl+Shift+Tab** | vai para a próxima ou para a anterior |
| **Ctrl+1…9** | vai para a aba de 1 a 8 (o 9 vai para a última) |
| **Alt+←** | volta na navegação por chave estrangeira |
| **Alt+Insert** | adiciona uma linha |
| **Ctrl+S** | salva a linha nova na grade |
| **Alt+H** | histórico de consultas |
| **Ctrl+clique** | copia o valor de uma célula |
| **F1** | mostra esta lista no app |

## Banco de demonstração

Para testar o plano de execução sem mexer nos bancos de verdade, existe um MySQL 8.4 de demonstração em Docker. Ele vem com uns 670 mil registros, montados para disparar cada diagnóstico. Na pasta do código, rode:

```powershell
powershell -ExecutionPolicy Bypass -File tools\demo-db\demo-db.ps1
```

O script cria o container `my-gui-demo`, acessível só em `127.0.0.1:3398`, e oferece adicionar a conexão `demo`. As consultas de teste estão em `tools\demo-db\consultas.sql`.

- `demo-db.ps1 down` apaga tudo.
- `demo-db.ps1 reset` recria do zero.
- `docker stop my-gui-demo` só desliga e mantém os dados.
