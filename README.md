<p align="center"><img src="docs/img/logo.svg" width="128" alt="Arqer DB"></p>

<p align="center">Cliente MySQL leve para Windows: abre rápido, não pesa e tem tudo o que você usa no dia a dia.</p>

![Arqer DB com uma tabela aberta](docs/img/tela-tabela.png)

- **Editor SQL** com cores, autocomplete de tabelas e colunas e formatação com um atalho.
- **Resultado em tabela**: filtre, exporte CSV, veja um registro "em pé" e navegue pelas chaves estrangeiras.
- **Edite registros** direto na grade, com salvar e descartar em lote.
- **Plano de execução visual**: mostra por que a consulta está lenta e sugere o índice ou a reescrita.
- **Abas que sobrevivem** a fechar o app ou reiniciar o PC: SQL, conexão, banco e histórico.
- **Senhas protegidas** no Gerenciador de Credenciais do Windows.
- **Atualiza com um clique**, sem git e sem baixar nada à mão.

O Arqer DB é a versão Windows do [mycli-gui](https://github.com/JoaoVitorMirandaBandeira/mycli-gui), de João Vitor Miranda Bandeira. Veja os [créditos](#créditos).

## Instalar

Abra o **PowerShell** (tecla Windows, digite `powershell`, Enter), cole a linha abaixo e tecle Enter:

```powershell
irm https://raw.githubusercontent.com/fdemarque/arqer-db/main/windows/update.ps1 | iex
```

Em menos de um minuto aparece o **Arqer DB** no Menu Iniciar.

- Não precisa de administrador nem de git.
- Precisa do Chrome ou do Edge, e o Edge já vem no Windows.
- Se você não tiver Python, o instalador instala o Python 3.13 sozinho, pelo winget e só para o seu usuário.

<details>
<summary>Prefere não colar comando no PowerShell?</summary>

Baixe o [código em .zip](https://github.com/fdemarque/arqer-db/archive/refs/heads/main.zip). Antes de extrair, clique com o botão direito no .zip > **Propriedades** > marque **Desbloquear** > OK. Extraia e dê dois cliques no `install.cmd`.

Com git: `git clone https://github.com/fdemarque/arqer-db.git`, depois `.\install.cmd` dentro da pasta.
</details>

## Começar a usar

1. Abra pelo **Menu Iniciar > Arqer DB** ou digite `arqer` num terminal.
2. Clique em **＋ Nova conexão** na barra lateral, preencha nome, host, porta, usuário e senha, clique em **Testar** e depois em **Salvar**.
3. Escolha o banco no topo. Clique numa tabela à esquerda para abrir, ou escreva o SQL e tecle **Ctrl+Enter**.

Já tem as conexões no DBeaver? Traga todas de uma vez, num terminal:

```powershell
arqer --dbeaver
```

O comando lê só os arquivos do seu DBeaver, sem nada pela rede, e guarda as senhas no Gerenciador de Credenciais. As conexões que você já tinha continuam lá.

### Atalhos que valem a pena decorar

| Quero | Atalho |
|---|---|
| Executar a consulta sob o cursor (ou a seleção) | **Ctrl+Enter** ou **F5** |
| Executar o script inteiro | **Ctrl+Shift+Enter** |
| Ver o plano de execução, sem executar | **Ctrl+E** |
| Formatar o SQL | **Ctrl+Shift+F** |
| Autocomplete | digite, ou **Ctrl+Espaço** |
| Nova aba, fechar aba, reabrir a última fechada | **Ctrl+T**, **Ctrl+W**, **Ctrl+Shift+T** |
| Histórico de consultas | **Alt+H** |
| Copiar o valor de uma célula | **Ctrl+clique** na célula |
| Todos os atalhos | **F1** ou o botão **⌨** |

### Plano de execução

Tecle **Ctrl+E** em qualquer consulta, inclusive `UPDATE` e `DELETE`. O app mostra como o MySQL vai executá-la, sem executar: as tabelas lidas inteiras ficam em vermelho e as que usam índice em verde. No topo aparecem os problemas encontrados, com o índice ou a reescrita sugeridos.

![Plano de execução de uma consulta](docs/img/tela-plano.png)

O [guia completo](docs/guia.md) explica a edição de registros, as chaves estrangeiras, os índices e todas as visões do plano de execução.

### No terminal

| Comando | O que faz |
|---|---|
| `arqer` | abre a janela |
| `arqer nome` | abre o mycli no terminal, já conectado (`arqer nome banco` já entra no banco) |
| `arqer -m` | escolhe a conexão num menu |
| `arqer -a` | adiciona uma conexão pelo terminal |
| `arqer -l` | lista as conexões |
| `arqer --update` | atualiza o app |
| `arqer --dbeaver` | importa as conexões MySQL do DBeaver |

## Atualizar

Você não precisa fazer nada além de um clique:

- **No app:** quando sai uma versão nova, aparece o botão verde **⬆ Atualizar** no topo. Clique, veja o que mudou e confirme. Em poucos segundos a janela recarrega já na versão nova.
- **Pelo Menu Iniciar:** **Atualizar Arqer DB**.
- **No terminal:** `arqer --update`.

O app procura versão nova ao abrir e a cada 6 horas. Para procurar agora, clique no número da versão, no canto de cima à direita.

Ao atualizar, suas conexões, senhas, abas, SQL e histórico continuam onde estão. Se a versão nova não abrir, o app volta sozinho para a anterior.

## Desinstalar

Vá em **Configurações > Aplicativos > Aplicativos instalados > Arqer DB > Desinstalar**.

As conexões (`%USERPROFILE%\.myclirc`) e as senhas (Gerenciador de Credenciais) ficam, para o caso de você reinstalar.

## Problemas comuns

| O que aconteceu | O que fazer |
|---|---|
| `arqer` não é reconhecido | Abra um terminal novo; o instalador acabou de pôr o `arqer` no PATH. |
| Não conecta | Confira a VPN, o host e a porta. O erro aparece no topo da janela. |
| MySQL 8 sem SSL dá erro de autenticação | Edite a conexão (**✎** na barra lateral) e marque **Usar SSL**. |
| Pede a senha toda vez | Edite a conexão (**✎** na barra lateral), digite a senha e salve. |
| Apareceu uma caixa de erro ao abrir | Rode de novo a linha de [Instalar](#instalar). O detalhe fica em `%LOCALAPPDATA%\arqer-db\cache\log`. |
| A atualização falhou | Normalmente é falta de internet ou o proxy. Use **Menu Iniciar > Atualizar Arqer DB** para ver a mensagem. |
| Quero ver ou apagar uma senha salva | Painel de Controle > Gerenciador de Credenciais > Credenciais do Windows, itens `Arqer DB:<conexão>`. |

## Para quem mantém

- **Publicar uma versão nova:** basta dar push no `main`. Em até 6 horas, ou na hora para quem clicar no número da versão, todo mundo vê o botão **⬆ Atualizar**. A primeira linha de cada commit aparece na lista "O que mudou", então escreva para quem usa.
- **Repositório público:** o atualizador e a instalação por uma linha acessam o GitHub sem login.
- **Por dentro:** pastas, senhas, como a atualização funciona, Controle Inteligente de Aplicativos e testes estão em [docs/windows.md](docs/windows.md).

## Créditos

O Arqer DB nasceu do **[mycli-gui](https://github.com/JoaoVitorMirandaBandeira/mycli-gui)**, criado por **[João Vitor Miranda Bandeira](https://github.com/JoaoVitorMirandaBandeira)**, com contribuições de Pedro Lucas Lopes de Oliveira e Renan Filgueiras. O editor SQL, o plano de execução visual, a edição de registros e quase tudo o que você usa no app vêm de lá. Esta versão leva o projeto para o Windows, com outro visual.

Também usa o [mycli](https://github.com/dbcli/mycli) para o terminal e o [PyMySQL](https://github.com/PyMySQL/PyMySQL) para falar com o banco. Para Linux, use o projeto original.
