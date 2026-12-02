"""arqer — comando do Arqer DB; versão Windows do bin/my do mycli-gui (mesmos comandos).

arqer            -> abre a janela gráfica
arqer -g alias   -> janela gráfica já na conexão "alias"
arqer -m         -> escolhe a conexão no terminal (fzf ou menu numerado)
arqer -a         -> adiciona conexão
arqer srv3311    -> abre direto
arqer srv3311 db -> abre já no banco "db"
arqer -l         -> lista aliases
arqer --update   -> baixa e instala a versão mais nova (também: botão no app)
arqer --dbeaver  -> importa as conexões MySQL do DBeaver

Roda com o Python do venv da instalação (bin\\arqer.cmd chama este arquivo).
"""
import getpass, os, re, shutil, signal, subprocess, sys, urllib.parse

APP_DIR = os.path.dirname(os.path.realpath(__file__))
CFG = os.path.join(os.path.expanduser('~'), '.myclirc')
LOCAL_DIR = os.path.join(os.environ.get('LOCALAPPDATA') or os.path.join(os.path.expanduser('~'), 'AppData', 'Local'),
                         'arqer-db')
LOG = os.path.join(LOCAL_DIR, 'cache', 'log')


def _load_wincred():
    """Senhas no Gerenciador de Credenciais (wincred.py: ao lado deste arquivo na instalação,
    em ../my-gui no repositório). Carregado pelo caminho porque o python -I não põe a pasta do
    script no sys.path. Sem ele, as senhas ficam no ~/.myclirc como no Linux."""
    import importlib.util
    for d in (APP_DIR, os.path.join(APP_DIR, '..', 'my-gui')):
        path = os.path.join(d, 'wincred.py')
        if os.path.isfile(path):
            spec = importlib.util.spec_from_file_location('wincred', path)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    return None


WINCRED = _load_wincred()


def cfg_lines():
    try:
        with open(CFG, encoding='utf-8') as f:
            return f.read().splitlines()
    except OSError:
        return []


def alias_lines():
    """(nome, linha) de cada alias da seção [alias_dsn], como o awk do bin/my."""
    out, inside = [], False
    for line in cfg_lines():
        if line.startswith('['):
            inside = line.startswith('[alias_dsn]')
            continue
        if inside and '=' in line and not line.lstrip().startswith(('#', ';')):
            out.append((line.split('=', 1)[0].strip(), line))
    return out


def aliases():
    return [name for name, _ in alias_lines()]


def add_alias(name):
    """arqer -a [nome]: pergunta host, porta, usuário e senha e grava no ~/.myclirc."""
    try:
        if not name:
            name = input('Nome da conexão (alias): ')
        if not name:
            sys.exit('cancelado')
        host = input('Host: ')
        if not host:
            sys.exit('cancelado')
        port = input('Porta [3306]: ') or '3306'
        user = input('Usuário: ')
        pw = getpass.getpass('Senha (vazio = perguntar ao conectar): ')
        ssl = 'true' if input('Usar SSL? [s/N]: ')[:1] in ('s', 'S', 'y', 'Y') else 'false'
    except (EOFError, KeyboardInterrupt):
        print()
        sys.exit('cancelado')
    if not re.fullmatch(r'[A-Za-z0-9_.-]+', name):
        sys.exit('Nome inválido: use só letras, números, _ . -')
    q = lambda s: urllib.parse.quote(s, safe='')
    if WINCRED:  # a senha vai para o Gerenciador de Credenciais, não para o arquivo
        try:
            if pw:
                WINCRED.put(name, pw, user)
            else:
                WINCRED.delete(name)
        except (OSError, ValueError) as e:
            sys.exit(f'Não consegui guardar a senha no Gerenciador de Credenciais: {e}')
    auth = q(user) + (':' + q(pw) if pw and not WINCRED else '')
    line = f'{name} = mysql://{auth}@{host}:{port}/?ssl={ssl}'
    lines = cfg_lines()
    out, inside, done = [], False, False
    for l in lines:
        if re.match(r'\s*\[', l):
            inside = l.strip() == '[alias_dsn]'
        if inside and re.match(rf'\s*{re.escape(name)}\s*=', l):
            print(f"Alias '{name}' já existia: substituído.")
            l = line
            done = True
        out.append(l)
        if inside and l.strip() == '[alias_dsn]' and not done and not any(
                re.match(rf'\s*{re.escape(name)}\s*=', x) for x in lines):
            out.append(line)
            done = True
    if not done:
        out += ['', '[alias_dsn]', line]
    tmp = CFG + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out) + '\n')
    os.replace(tmp, CFG)
    print(f"Conexão '{name}' salva. Use: arqer {name}")


def open_gui(args):
    """Sobe o servidor da janela sem console e solto do terminal (o setsid -f do Linux)."""
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    try:  # log com teto: passou de 1 MB, vira log.1 (falha calada se a janela já estiver aberta com ele)
        if os.path.getsize(LOG) > 1_000_000:
            os.replace(LOG, LOG + '.1')
    except OSError:
        pass
    exe = os.path.join(os.path.dirname(sys.executable), 'pythonw.exe')
    if not os.path.isfile(exe):
        exe = sys.executable
    cmd = [exe, '-I', os.path.join(APP_DIR, 'server.py'), *args]
    flags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP
    with open(LOG, 'ab') as log:
        # Fora do "job" do terminal, para fechar o terminal não derrubar a janela; se o job
        # não permitir, sobe dentro dele mesmo.
        for extra in (0x01000000, 0):  # CREATE_BREAKAWAY_FROM_JOB
            try:
                subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=log, stderr=log,
                                 creationflags=flags | extra, close_fds=True)
                return
            except OSError:
                if not extra:
                    raise


def pick():
    """Menu no terminal: fzf se houver, senão lista numerada."""
    names = aliases()
    fzf = shutil.which('fzf')
    if fzf:
        try:
            r = subprocess.run([fzf, '--prompt=mysql> ', '--height=40%'], input='\n'.join(names) + '\n',
                               stdout=subprocess.PIPE, text=True, encoding='utf-8')
        except OSError:  # ex.: bloqueado pelo Controle de Aplicativos; cai no menu numerado
            r = None
        if r is not None:
            sel = r.stdout.strip()
            if r.returncode or not sel:
                sys.exit(r.returncode or 1)
            return sel
    for i, n in enumerate(names, 1):
        print(f'{i}) {n}')
    while True:
        try:
            ans = input('Conexão (número ou nome): ')
        except (EOFError, KeyboardInterrupt):
            print()
            sys.exit(1)
        if not ans:
            sys.exit(0)
        if re.fullmatch(r'[0-9]+', ans) and 1 <= int(ans) <= len(names):
            return names[int(ans) - 1]
        matches = [a for a in names if ans in a]
        if len(matches) == 1:
            return matches[0]
        if ans in matches:
            return ans
        print(f"  '{ans}' não encontrado ou ambíguo ({' '.join(matches) or 'nenhum'})")


def update():
    """arqer --update: baixa a versão mais nova do GitHub e reinstala (o mesmo do botão no app)."""
    script = os.path.join(APP_DIR, 'update.ps1')
    if not os.path.isfile(script):
        sys.exit('update.ps1 não encontrado: rode o install.cmd de novo.')
    ps = os.path.join(os.environ.get('SystemRoot') or r'C:\Windows', 'System32', 'WindowsPowerShell',
                      'v1.0', 'powershell.exe')
    env = dict(os.environ, ARQERDB_DIR=os.path.dirname(APP_DIR))
    return subprocess.call([ps, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script], env=env)


def import_dbeaver(args):
    """arqer --dbeaver [pasta]: traz as conexões MySQL do DBeaver e já guarda as senhas no Gerenciador."""
    for path in (os.path.join(APP_DIR, 'import_dbeaver.py'),
                 os.path.join(APP_DIR, '..', 'tools', 'import_dbeaver.py')):
        if os.path.isfile(path):
            break
    else:
        sys.exit('import_dbeaver.py não encontrado: rode o install.cmd de novo.')
    rc = subprocess.call([sys.executable, '-I', path, *args])
    if rc == 0 and WINCRED:
        try:
            moved = WINCRED.migrate(CFG)
            if moved:
                print(f'Senhas guardadas no Gerenciador de Credenciais: {len(moved)}.')
        except Exception as e:  # noqa
            print(f'aviso: as senhas ficaram no ~/.myclirc ({e}); serão movidas ao abrir o app.', file=sys.stderr)
    return rc


def mycli_cmd():
    # Pelo python.exe (assinado) e não pelo mycli.exe que o pip gera: o Controle Inteligente de
    # Aplicativos do Windows bloqueia esses lançadores sem assinatura.
    return [sys.executable, '-I', '-m', 'mycli.main']


def main(argv):
    if WINCRED:  # senhas em texto puro no ~/.myclirc (ex.: vindas do import_dbeaver) -> Gerenciador
        try:
            WINCRED.migrate(CFG)
        except Exception as e:  # noqa: nunca impede o comando
            print(f'aviso: não movi as senhas para o Gerenciador de Credenciais ({e})', file=sys.stderr)
    if argv[:1] in (['--update'], ['-u']):
        return update()
    if argv[:1] == ['--dbeaver']:
        return import_dbeaver(argv[1:])
    if argv[:1] == ['-l']:
        for name in aliases():
            print(name)
        return 0
    if argv[:1] == ['-a']:
        add_alias(argv[1] if len(argv) > 1 else '')
        return 0
    if not argv or argv[0] == '-g':
        open_gui(argv[1:])
        return 0
    if argv[0] == '-m':
        argv = [''] + argv[1:]
    sel = argv[0] or pick()
    rest = argv[1:]
    # SSL por conexão: só liga com "?ssl=true" no alias; sem isso (ou ssl=false) vai --ssl-mode off,
    # pois vários servidores recusam SSL com os mycli novos.
    on = any(name == sel and re.search(r'[?&]ssl=true', line.lower()) for name, line in alias_lines())
    ssl = [] if on else ['--ssl-mode', 'off']
    db = []
    if rest and rest[0] and not rest[0].startswith('-'):
        db = ['--init-command', 'use `' + rest[0].replace('`', '``') + '`']
        rest = rest[1:]
    # --myclirc: o mycli novo prefere ~/.config/mycli/myclirc se existir; as conexões estão no ~/.myclirc.
    cmd = mycli_cmd() + ['--myclirc', CFG] + ssl + db + rest + [sel]
    env = None
    if WINCRED and not any(name == sel and _has_password(line) for name, line in alias_lines()):
        try:
            pw = WINCRED.get(sel)
        except OSError:
            pw = None
        if pw:  # pelo ambiente só deste processo filho: não aparece na linha de comando
            env = dict(os.environ, MYSQL_PWD=pw)
    signal.signal(signal.SIGINT, signal.SIG_IGN)  # o Ctrl+C é do mycli, não deste processo
    return subprocess.call(cmd, env=env)


def _has_password(line):
    """O DSN do alias ainda tem senha escrita (ex.: ${VAR}, que a migração não move)?"""
    dsn = line.split('=', 1)[1].strip()
    return WINCRED.split_password(dsn)[1] is not None or bool(re.search(r'://[^/@]*:[^/@]*\$\{', dsn))


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
