"""Senhas no Gerenciador de Credenciais (my-gui/wincred.py). Só roda no Windows.

Usa credenciais de teste "Arqer DB:zz-arqerdb-test*" e apaga todas no fim.
"""
import importlib.util, os, tempfile, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = 'zz-arqerdb-test'


def load():
    spec = importlib.util.spec_from_file_location('wincred', os.path.join(ROOT, 'my-gui', 'wincred.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


@unittest.skipUnless(os.name == 'nt', 'Gerenciador de Credenciais só existe no Windows')
class WinCredTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.w = load()

    def tearDown(self):
        for s in ('', '-1', '-2', '-3', '-4'):
            self.w.delete(A + s)

    def test_split_password(self):
        sp = self.w.split_password
        cases = {
            'mysql://root:demo@127.0.0.1:3398/?ssl=false': ('mysql://root@127.0.0.1:3398/?ssl=false', 'demo', 'root'),
            'mysql://u%40x:p%3Aa%40b%2F@h:3306/db?ssl=true': ('mysql://u%40x@h:3306/db?ssl=true', 'p:a@b/', 'u@x'),
            "'mysql://u:p@h'": ("'mysql://u@h'", 'p', 'u'),
            'mysql://u@h:3306/': ('mysql://u@h:3306/', None, None),
            'mysql://u:${PW}@h': ('mysql://u:${PW}@h', None, None),
            'mysql://u:@h': ('mysql://u:@h', None, None),
            'mysql://h:3306': ('mysql://h:3306', None, None),
            'nonsense': ('nonsense', None, None),
        }
        for dsn, want in cases.items():
            self.assertEqual(sp(dsn), want, dsn)

    def test_roundtrip(self):
        w = self.w
        self.assertIsNone(w.get(A))
        w.put(A, 'sênha€ 😀', 'root')
        self.assertEqual(w.get(A), 'sênha€ 😀')
        w.put(A, 'outra')
        self.assertEqual(w.get(A), 'outra')
        w.delete(A)
        self.assertIsNone(w.get(A))
        w.delete(A)  # apagar de novo não é erro
        with self.assertRaises(ValueError):
            w.put(A, '')

    def test_migrate(self):
        w = self.w
        src = ('[main]\r\nx = mysql://a:NOTALIAS@h\r\n\r\n[alias_dsn]\r\n# c = mysql://c:comment@h\r\n'
               f'{A}-1 = mysql://root:p%40ss@127.0.0.1:3398/?ssl=false\r\n{A}-2=mysql://u@h\r\n'
               f'  {A}-3 =  "mysql://u:${{X}}@h"  \r\n{A}-4 = mysql://u:q=1@h/db?ssl=true\r\n'
               '[other]\r\nk = mysql://z:zz@h\r\n')
        with tempfile.TemporaryDirectory() as d:
            cfg = os.path.join(d, '.myclirc')
            with open(cfg, 'wb') as f:
                f.write(b'\xef\xbb\xbf' + src.encode())
            self.assertEqual(w.migrate(cfg), [f'{A}-1', f'{A}-4'])
            with open(cfg, 'rb') as f:
                out = f.read()
            want = src.replace('mysql://root:p%40ss@', 'mysql://root@').replace('mysql://u:q=1@h', 'mysql://u@h')
            self.assertEqual(out, b'\xef\xbb\xbf' + want.encode())
            self.assertEqual(w.get(f'{A}-1'), 'p@ss')
            self.assertEqual(w.get(f'{A}-4'), 'q=1')
            self.assertIsNone(w.get(f'{A}-2'))
            self.assertEqual(w.migrate(cfg), [])  # segunda vez não muda nada
            with open(cfg, 'rb') as f:
                self.assertEqual(f.read(), out)
            self.assertEqual(w.migrate(cfg + '-inexistente'), [])


if __name__ == '__main__':
    unittest.main()
