"""Senhas das conexões no Gerenciador de Credenciais do Windows (só Windows).

O ~/.myclirc guarda os aliases em texto puro, senha inclusive. No Windows a senha vai para o
Gerenciador de Credenciais (criptografada pelo DPAPI, presa à conta do usuário) e o alias fica no
~/.myclirc sem ela. O my-gui lê a senha daqui; o comando `my` a passa ao mycli por MYSQL_PWD.

Só ctypes + advapi32.dll do sistema: nenhum .exe ou .dll novo, nada para o Controle Inteligente
de Aplicativos bloquear. As credenciais aparecem no Painel de Controle > Gerenciador de
Credenciais > Credenciais do Windows como "Arqer DB:<alias>".
"""
import ctypes, os, re, time, urllib.parse
from ctypes import wintypes

PREFIX = 'Arqer DB:'
CRED_TYPE_GENERIC = 1
CRED_PERSIST_LOCAL_MACHINE = 2   # fica nesta máquina, nesta conta (não vai no perfil móvel)
ERROR_NOT_FOUND = 1168
MAX_BLOB = 2560                  # CRED_MAX_CREDENTIAL_BLOB_SIZE (5 * 512 bytes)


class _FILETIME(ctypes.Structure):
    _fields_ = [('lo', wintypes.DWORD), ('hi', wintypes.DWORD)]


class _CREDENTIAL(ctypes.Structure):
    _fields_ = [('Flags', wintypes.DWORD), ('Type', wintypes.DWORD), ('TargetName', wintypes.LPWSTR),
                ('Comment', wintypes.LPWSTR), ('LastWritten', _FILETIME),
                ('CredentialBlobSize', wintypes.DWORD), ('CredentialBlob', ctypes.POINTER(ctypes.c_ubyte)),
                ('Persist', wintypes.DWORD), ('AttributeCount', wintypes.DWORD),
                ('Attributes', ctypes.c_void_p), ('TargetAlias', wintypes.LPWSTR),
                ('UserName', wintypes.LPWSTR)]


_PCRED = ctypes.POINTER(_CREDENTIAL)
_adv = ctypes.WinDLL('advapi32', use_last_error=True)
_adv.CredReadW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, ctypes.POINTER(_PCRED)]
_adv.CredReadW.restype = wintypes.BOOL
_adv.CredWriteW.argtypes = [_PCRED, wintypes.DWORD]
_adv.CredWriteW.restype = wintypes.BOOL
_adv.CredDeleteW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD]
_adv.CredDeleteW.restype = wintypes.BOOL
_adv.CredFree.argtypes = [ctypes.c_void_p]
_adv.CredFree.restype = None


def get(alias):
    """Senha guardada para o alias, ou None se não houver."""
    p = _PCRED()
    if not _adv.CredReadW(PREFIX + alias, CRED_TYPE_GENERIC, 0, ctypes.byref(p)):
        err = ctypes.get_last_error()
        if err == ERROR_NOT_FOUND:
            return None
        raise ctypes.WinError(err)
    try:
        c = p.contents
        return ctypes.string_at(c.CredentialBlob, c.CredentialBlobSize).decode('utf-16-le')
    finally:
        _adv.CredFree(p)


def put(alias, password, user=''):
    """Grava (ou substitui) a senha do alias e confere lendo de volta."""
    if not password:
        raise ValueError('senha vazia')
    blob = password.encode('utf-16-le')
    if len(blob) > MAX_BLOB:
        raise ValueError('senha longa demais para o Gerenciador de Credenciais')
    buf = (ctypes.c_ubyte * len(blob)).from_buffer_copy(blob)
    c = _CREDENTIAL(Type=CRED_TYPE_GENERIC, TargetName=PREFIX + alias,
                    Comment='Arqer DB: senha da conexão MySQL', CredentialBlobSize=len(blob),
                    CredentialBlob=ctypes.cast(buf, ctypes.POINTER(ctypes.c_ubyte)),
                    Persist=CRED_PERSIST_LOCAL_MACHINE, UserName=user or None)
    if not _adv.CredWriteW(ctypes.byref(c), 0):
        raise ctypes.WinError(ctypes.get_last_error())
    if get(alias) != password:
        raise OSError('o Gerenciador de Credenciais não devolveu a senha gravada')


def delete(alias):
    """Apaga a senha do alias (sem erro se não houver)."""
    if not _adv.CredDeleteW(PREFIX + alias, CRED_TYPE_GENERIC, 0):
        err = ctypes.get_last_error()
        if err != ERROR_NOT_FOUND:
            raise ctypes.WinError(err)


# ---------------------------------------------------- migração do ~/.myclirc ---
_LINE = re.compile(r'^(\s*)([^\s=#;\[][^=]*?)(\s*=\s*)(.*?)(\s*)$')


def split_password(dsn):
    """'mysql://u:p@h:3306/x' -> ('mysql://u@h:3306/x', 'p', 'u'); sem senha -> (dsn, None, None).

    Mexe só na senha (o resto do texto fica idêntico). Não toca em senha com ${VAR}: o mycli expande
    variáveis de ambiente nos aliases, e aí a senha nem está no arquivo.
    """
    q = dsn[:1] if dsn[:1] in ('"', "'") and dsn.endswith(dsn[:1]) and len(dsn) > 1 else ''
    inner = dsn[1:-1] if q else dsn
    i = inner.find('://')
    if i < 0:
        return dsn, None, None
    start = i + 3
    end = len(inner)
    for ch in '/?#':
        j = inner.find(ch, start)
        if j >= 0:
            end = min(end, j)
    netloc = inner[start:end]
    at = netloc.rfind('@')
    if at < 0:
        return dsn, None, None
    userinfo, hostport = netloc[:at], netloc[at + 1:]
    user_raw, sep, pw_raw = userinfo.partition(':')
    if not sep or not pw_raw or '$' in pw_raw:
        return dsn, None, None
    new = inner[:start] + user_raw + '@' + hostport + inner[end:]
    return q + new + q, urllib.parse.unquote(pw_raw), urllib.parse.unquote(user_raw)


def _replace(src, dst):
    for attempt in range(20):  # antivírus/indexador seguram o arquivo por instantes
        try:
            return os.replace(src, dst)
        except PermissionError:
            if attempt == 19:
                raise
            time.sleep(0.05)


def migrate(cfg):
    """Move para o Gerenciador de Credenciais as senhas em texto puro da seção [alias_dsn].

    Cada senha só sai do arquivo depois de gravada e conferida; o arquivo é regravado de uma vez
    (temporário + rename), mantendo o resto byte a byte. Devolve os aliases migrados.
    """
    try:
        with open(cfg, 'rb') as f:
            raw = f.read()
    except OSError:
        return []
    bom = raw.startswith(b'\xef\xbb\xbf')
    try:
        text = raw[3:].decode('utf-8') if bom else raw.decode('utf-8')
    except UnicodeDecodeError:
        return []
    lines = text.splitlines(keepends=True)
    done, inside = [], False
    for n, line in enumerate(lines):
        body = line.rstrip('\r\n')
        s = body.strip()
        if s.startswith('['):
            inside = s == '[alias_dsn]'
            continue
        if not inside or not s or s.startswith(('#', ';')):
            continue
        m = _LINE.match(body)
        if not m:
            continue
        name = m.group(2).strip()
        new_dsn, pw, user = split_password(m.group(4))
        if pw is None:
            continue
        try:
            put(name, pw, user)
        except (OSError, ValueError):
            continue  # fica como estava: melhor a senha no arquivo que uma conexão quebrada
        lines[n] = m.group(1) + m.group(2) + m.group(3) + new_dsn + m.group(5) + line[len(body):]
        done.append(name)
    if done:
        tmp = cfg + '.tmp'
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | getattr(os, 'O_BINARY', 0), 0o600)
        with os.fdopen(fd, 'wb') as f:
            f.write((b'\xef\xbb\xbf' if bom else b'') + ''.join(lines).encode('utf-8'))
            f.flush()
            os.fsync(f.fileno())
        _replace(tmp, cfg)
    return done
