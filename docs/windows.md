# Arqer DB por dentro (Windows)

Notas para quem mantém o app. Para usar, veja o [README](../README.md).

O Arqer DB é a versão Windows do [mycli-gui](https://github.com/JoaoVitorMirandaBandeira/mycli-gui), projeto original de João Vitor Miranda Bandeira. O backend é um servidor Python local (`my-gui/server.py`, com pymysql). A interface é uma página única (`my-gui/index.html`), aberta numa janela `--app` do Chrome ou do Edge. As diferenças do Windows ficam atrás de `IS_WIN`, e o comportamento no Linux é o mesmo do projeto original.

## Onde fica cada coisa

| O quê | Onde |
|---|---|
| Programa | `%LOCALAPPDATA%\Programs\arqer-db` (`app`, `bin`, `venv`) |
| Versão instalada | `app\VERSION` (versão do app) e `app\COMMIT` (commit do GitHub) |
| Abas, histórico, perfil do navegador | `%LOCALAPPDATA%\arqer-db` |
| Log da janela | `%LOCALAPPDATA%\arqer-db\cache\log` (vira `log.1` ao passar de 1 MB) |
| Conexões | `%USERPROFILE%\.myclirc` (o mesmo arquivo do mycli) |
| Senhas | Gerenciador de Credenciais, itens `Arqer DB:<alias>` |
| Atalhos | Menu Iniciar: **Arqer DB** e **Atualizar Arqer DB** |
| Desinstalação | Configurações > Aplicativos (registro em `HKCU\…\Uninstall\ArqerDB`) |

Nada exige administrador: tudo fica no perfil do usuário. Os nomes são próprios do Arqer DB (pastas, senhas, comando `arqer`), então ele convive com outras instalações do mycli-gui na mesma máquina.

## Instalação

O `windows/install.ps1`, chamado pelo `install.cmd` ou pelo `update.ps1`:

1. **Python:** procura o Python 3.9 ou mais novo. Se não achar, instala o 3.13 pelo winget, só para o usuário.
2. **Ambiente:** cria o `venv` com `pymysql` e `mycli`.
3. **Arquivos:** copia tudo para `app` e grava o `COMMIT`. O commit vem do `-Commit` passado pelo atualizador, ou do `git rev-parse HEAD` se for um clone.
4. **Integração com o Windows:** cria os atalhos, a entrada em Aplicativos e o `arqer` no PATH do usuário.

Rodar de novo reinstala por cima, sem tocar em conexões, senhas, abas ou histórico. O `-NoShortcut` e o `-NoPath` deixam de fora o Menu Iniciar e o PATH, o que serve para testes.

## Atualização

> O atualizador acessa o GitHub sem login, por isso o repositório precisa continuar **público**.

Não há releases nem número de versão a subir: **a versão é o último commit do `main`**. Publicar é dar push.

1. **Verificação:** o servidor consulta `api.github.com/repos/fdemarque/arqer-db/commits` ao abrir e a cada 6 horas, e compara com o `app\COMMIT`. As primeiras linhas dos commits novos viram a lista "O que mudou". Um commit local que o GitHub não conhece (cópia de desenvolvimento) não conta como atualização.
2. **Botão ⬆ Atualizar:** o servidor copia `app` para `%LOCALAPPDATA%\arqer-db\cache\app-backup` e roda o `app\update.ps1` sem janela.
3. **O `update.ps1`:**
   - baixa `github.com/<repo>/archive/<sha>.zip` por HTTPS;
   - extrai numa pasta temporária;
   - roda o `windows\install.ps1` daquele commit, com `-Commit <sha>`.
4. **Troca de servidor:** o servidor sobe o servidor novo, espera ele responder e passa a página para o endereço dele. Se algo falhar, devolve o `app` do backup.

O `arqer --update` e o atalho **Atualizar Arqer DB** rodam o mesmo `update.ps1`. A instalação pelo `irm … | iex` também é esse script: sem `app\COMMIT`, ele simplesmente instala.

Regras do `update.ps1`:

- **Só ASCII:** o `irm | iex` e o PowerShell 5.1, que lê arquivo sem BOM como ANSI, entendem do mesmo jeito.
- **Sem `exit` pelo `iex`:** fecharia o PowerShell de quem colou o comando.
- **Variáveis de ambiente opcionais:**
  - `ARQERDB_DIR`: pasta da instalação;
  - `ARQERDB_FORCE=1`: reinstala mesmo sem novidade;
  - `ARQERDB_NOSHORTCUT=1`: não mexe no Menu Iniciar;
  - `ARQERDB_NOPATH=1`: não mexe no PATH.

## Senhas

`my-gui/wincred.py` usa a API do Gerenciador de Credenciais (`CredReadW`, `CredWriteW` e `CredDeleteW`) por `ctypes`, sem dependência nova.

- **Proteção:** as credenciais são criptografadas pelo DPAPI e presas à conta do Windows.
- **Migração:** senhas em texto puro no `.myclirc` são movidas na próxima vez que o app ou o `arqer` rodam. Vêm de versões antigas, do `import_dbeaver.py` ou foram escritas à mão. Cada senha só sai do arquivo depois de gravada e conferida, e o resto do arquivo fica byte a byte igual.
- **Exceção:** senhas no formato `${VAR}` ficam no arquivo, porque o mycli as lê do ambiente.
- **No terminal:** o `arqer` entrega a senha ao mycli por `MYSQL_PWD`, só no ambiente daquele processo.
- **Desinstalar:** não apaga as senhas, assim como não apaga as conexões.

## Controle Inteligente de Aplicativos

Com ele ligado, o Windows bloqueia executáveis e DLLs sem assinatura e sem reputação. Por isso, e porque assinar código custa dinheiro, o app não tem `.exe` próprio:

- **Sem `.exe` do pip:** tudo roda pelo `python.exe`, `pythonw.exe` e `powershell.exe`, que são assinados. O mycli roda com `python -m mycli.main`, e não pelo `mycli.exe` que o pip gera.
- **sqlglot:** quando o acelerador compilado (`sqlglotc`) é bloqueado, o instalador o remove e o sqlglot usa a versão em Python.
- **cryptography:** se o instalador avisar que ele foi bloqueado, conexões MySQL 8 sem SSL podem falhar. Nesse caso, marque **Usar SSL** na conexão.

## Robustez

- **Erros visíveis:** sem console, um erro ao abrir o app aparece numa caixa de mensagem e vai para o log.
- **Uma instância só:** um mutex (`Local\ArqerDB-start`) faz cliques repetidos no atalho reabrirem a janela do servidor que já está rodando.
- **Instalação incompleta:** o `arqer.cmd` e o `arqer.ps1` avisam se o `venv` sumiu, e pedem para instalar de novo.
- **Desinstalação de teste:** o `uninstall.ps1` só remove os atalhos e a entrada em Aplicativos que apontam para a pasta que está removendo. Assim, testar numa pasta temporária não estraga a instalação de verdade.

## Visual e ícone

- **Visual:** neutro e só no tema escuro: fundo preto, cinzas sem tom e destaque em laranja fluorescente (`#ff6b1a`). Botões em pílula, botões de ícone redondos, abas com indicador embaixo, aviso no estilo snackbar e barras de rolagem finas.
- **Ícone e logo:** um dado D4 laranja visto de cima, com as 3 faces à mostra e um 4 em cada uma, sobre um quadrado preto. O logo, sem texto, fica em `docs\img\logo.svg`. Em até 40 px (cabeçalho do app, ícones pequenos do `.ico`) os números somem, por um `@media` dentro do próprio SVG, porque viram ruído. O `windows\my-gui.ico` é gerado do `my-gui\my-gui.svg` com `python windows\make_ico.py`.

## Testes

```powershell
node --test tests\sql-editor.test.cjs tests\plan.test.cjs tests\format.test.cjs tests\rewrite.test.cjs
& "$env:LOCALAPPDATA\Programs\arqer-db\venv\Scripts\python.exe" -m unittest discover -s tests
```

O `tests\test_wincred.py` cria e apaga credenciais `zz-arqerdb-test*` de verdade no Gerenciador.

Cuidado ao subir o servidor de teste com um `.myclirc` temporário que tenha senhas: a migração as leva para o Gerenciador real. Apague depois.

## Editor SQL

O bundle do editor fica dentro do `my-gui/index.html`, para o app funcionar offline. Depois de mudar as dependências ou os exports, rode:

1. `npm ci --prefix tools/sql-editor`;
2. `npm run build --prefix tools/sql-editor`;
3. `npm run check --prefix tools/sql-editor`, para conferir o bundle.
