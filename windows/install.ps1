#requires -Version 5.1
<#
  Instalação no Windows em um passo:  install.cmd   (na raiz do repositório)

  - Usa o Python 3.9+ que já estiver instalado e cria um ambiente próprio (venv) com pymysql e mycli.
  - Copia os arquivos para %LOCALAPPDATA%\Programs\arqer-db (não precisa de administrador).
  - Cria o atalho "Arqer DB" no Menu Iniciar e põe o comando "arqer" no PATH do usuário.
  Rodar de novo atualiza a instalação; conexões e abas são mantidas.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\arqer-db'),
    [switch]$NoPath,      # não mexe no PATH do usuário
    [switch]$NoShortcut,  # não cria o atalho no Menu Iniciar
    [string]$Commit = ''  # commit do código instalado (o update.ps1 informa; senão vem do git, se houver)
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$venv = Join-Path $InstallDir 'venv'
$app = Join-Path $InstallDir 'app'
$bin = Join-Path $InstallDir 'bin'
$vpy = Join-Path $venv 'Scripts\python.exe'
$vpyw = Join-Path $venv 'Scripts\pythonw.exe'

function Invoke-Native([string]$Exe, [string[]]$Arguments) {
    # Saída direto no console; no PowerShell 5.1 o stderr redirecionado viraria erro com 'Stop'.
    $ErrorActionPreference = 'Continue'
    & $Exe @Arguments | Out-Host
    return $LASTEXITCODE
}

function Test-Python([string]$Exe, [string[]]$Prefix) {
    $ErrorActionPreference = 'Continue'
    try {
        $out = @(& $Exe @Prefix -c 'import sys; print(sys.executable); print(int(sys.version_info >= (3, 9)))' 2>$null)
    } catch { return $null }
    if ($LASTEXITCODE -eq 0 -and $out.Count -ge 2 -and $out[1] -eq '1' -and (Test-Path -LiteralPath $out[0])) {
        return $out[0]
    }
    return $null
}

function Test-Import([string]$Code) {
    $ErrorActionPreference = 'Continue'
    & $vpy -I -c $Code 2>$null | Out-Null
    return $LASTEXITCODE -eq 0
}

function Find-Python {
    foreach ($c in @(@('py', '-3'), @('python'), @('python3'))) {
        $cmd = Get-Command $c[0] -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { continue }
        $found = Test-Python $cmd.Source @($c | Select-Object -Skip 1)
        if ($found) { return $found }
    }
    # Instalado agora há pouco (ex.: pelo winget): ainda não está no PATH desta janela.
    $roots = @((Join-Path $env:LOCALAPPDATA 'Programs\Python'), $env:ProgramFiles) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    $dirs = @(Get-ChildItem -LiteralPath $roots -Directory -Filter 'Python3*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    foreach ($d in $dirs) {
        $exe = Join-Path $d.FullName 'python.exe'
        if (Test-Path -LiteralPath $exe) {
            $found = Test-Python $exe @()
            if ($found) { return $found }
        }
    }
    return $null
}

function Install-PythonWinget {
    # Sem Python: instala o oficial (python.org, assinado) pelo winget, só para este usuário.
    $winget = Get-Command winget -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $winget) { return $false }
    Write-Host 'Python não encontrado: instalando o Python 3.13 pelo winget (só para o seu usuário)…'
    $rc = Invoke-Native $winget.Source @('install', '-e', '--id', 'Python.Python.3.13', '--scope', 'user', '--silent',
                                         '--accept-package-agreements', '--accept-source-agreements')
    return $rc -eq 0
}

function Find-Browser {
    foreach ($b in @(@('chrome.exe', 'Google\Chrome\Application'), @('brave.exe', 'BraveSoftware\Brave-Browser\Application'),
                     @('msedge.exe', 'Microsoft\Edge\Application'))) {
        foreach ($root in 'HKCU:', 'HKLM:') {
            $p = (Get-ItemProperty -LiteralPath "$root\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$($b[0])" -ErrorAction SilentlyContinue).'(default)'
            if ($p -and (Test-Path -LiteralPath $p.Trim('"'))) { return $p.Trim('"') }
        }
        foreach ($base in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA) {
            if ($base -and (Test-Path -LiteralPath (Join-Path $base "$($b[1])\$($b[0])"))) { return (Join-Path $base "$($b[1])\$($b[0])") }
        }
    }
    return $null
}

function Add-UserPath([string]$Dir) {
    # Pelo registro, mantendo o tipo do valor: o SetEnvironmentVariable do .NET gravaria REG_SZ e
    # quebraria entradas como %USERPROFILE%\... que já estejam no PATH.
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    try {
        $raw = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $parts = @($raw -split ';' | Where-Object { $_ -ne '' })
        if ($parts | Where-Object { $_.TrimEnd('\') -eq $Dir.TrimEnd('\') }) { return $false }
        $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
        if ($key.GetValueNames() -contains 'Path') { $kind = $key.GetValueKind('Path') }
        $key.SetValue('Path', (($parts + $Dir) -join ';'), $kind)
    } finally { $key.Close() }
    # Avisa o Explorer e os terminais novos de que o ambiente mudou (WM_SETTINGCHANGE).
    [Environment]::SetEnvironmentVariable('MY_GUI_INSTALL', '1', 'User')
    [Environment]::SetEnvironmentVariable('MY_GUI_INSTALL', $null, 'User')
    return $true
}

function Get-UserPolicy {
    # A política de um terminal comum: ignora o escopo Process (o install.cmd roda com Bypass).
    foreach ($scope in 'MachinePolicy', 'UserPolicy', 'CurrentUser', 'LocalMachine') {
        $p = "$(Get-ExecutionPolicy -Scope $scope)"
        if ($p -ne 'Undefined') { return $p }
    }
    return 'Restricted'  # padrão do Windows cliente
}

function Test-DoubleClick {
    # install.cmd aberto pelo Explorer: a janela fecharia antes de dar para ler o resultado.
    try {
        $me = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
        $cmd = Get-CimInstance Win32_Process -Filter "ProcessId=$($me.ParentProcessId)"
        $top = Get-CimInstance Win32_Process -Filter "ProcessId=$($cmd.ParentProcessId)"
        return $cmd.Name -eq 'cmd.exe' -and $top.Name -eq 'explorer.exe'
    } catch { return $false }
}

function Install-MyGui {
Write-Host 'Arqer DB (Windows)' -ForegroundColor Cyan

# 0) arquivos do repositório
$files = 'my-gui\server.py', 'my-gui\wincred.py', 'my-gui\index.html', 'my-gui\my-gui.svg', 'my-gui\VERSION',
         'windows\arqer.py', 'windows\arqer.cmd', 'windows\arqer.ps1', 'windows\my-gui.ico', 'windows\update.ps1',
         'windows\uninstall.ps1', 'tools\import_dbeaver.py'
foreach ($f in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $repo $f))) { throw "Arquivo faltando: $f. Rode o install.cmd de dentro do repositório." }
}

# 1) Python (o instalador não instala o Python sozinho)
$py = Find-Python
if (-not $py -and (Install-PythonWinget)) { $py = Find-Python }
if (-not $py) {
    Write-Host 'Não achei o Python 3.9 ou mais novo. Instale e rode o install.cmd de novo:' -ForegroundColor Yellow
    Write-Host '  winget install -e --id Python.Python.3.13'
    Write-Host '  (ou baixe em https://www.python.org/downloads/windows/)'
    throw 'Python 3.9+ não encontrado.'
}
Write-Host "Python: $py"

# 2) ambiente próprio com as dependências (só instala o que falta)
if ((Test-Path -LiteralPath $vpy) -and -not (Test-Python $vpy @())) {
    Write-Host 'O ambiente do Arqer DB está quebrado (o Python foi atualizado ou removido?); recriando.'
    try { Remove-Item -LiteralPath $venv -Recurse -Force } catch {
        throw "Não consegui apagar $venv. Feche as janelas do Arqer DB e os terminais com o mycli e rode de novo."
    }
}
if (-not (Test-Path -LiteralPath $vpy)) {
    Write-Host 'Criando o ambiente Python do Arqer DB…'
    if ((Invoke-Native $py @('-m', 'venv', $venv)) -ne 0 -or -not (Test-Path -LiteralPath $vpy)) { throw 'Falha ao criar o ambiente Python (venv).' }
}
Write-Host 'Instalando o que falta: mycli, pymysql…'
# O mycli vem primeiro porque fixa as versões das dependências (inclusive a do cryptography). O
# Controle Inteligente de Aplicativos avalia cada binário: uma versão recém-lançada pode ser bloqueada
# enquanto a anterior, já conhecida, passa.
# O mycli só é (re)instalado se ainda não carregar: com ele já pronto, o pip não toca no ambiente.
$mycliOk = Test-Import 'import mycli.main'
if (-not $mycliOk) {
    $mycliOk = (Invoke-Native $vpy @('-m', 'pip', 'install', '--disable-pip-version-check', '--quiet', 'mycli')) -eq 0
    if ($mycliOk -and -not (Test-Import 'import mycli.main')) {
        # O Controle Inteligente de Aplicativos bloqueia DLLs sem assinatura. O sqlglotc é só um acelerador
        # compilado do sqlglot; sem ele o mycli usa a versão em Python, que já vem no sqlglot.
        Write-Host 'O Windows bloqueou o acelerador compilado do sqlglot; usando a versão em Python.'
        Invoke-Native $vpy @('-m', 'pip', 'uninstall', '--disable-pip-version-check', '--yes', '--quiet', 'sqlglotc') | Out-Null
        $mycliOk = Test-Import 'import mycli.main'
    }
}
if (-not $mycliOk) { Write-Host 'Aviso: o mycli não carregou; a janela funciona, mas "arqer nome" no terminal não.' -ForegroundColor Yellow }
# [rsa] traz o cryptography: o login padrão do MySQL 8 (caching_sha2_password) sem SSL precisa dele.
if ((Invoke-Native $vpy @('-m', 'pip', 'install', '--disable-pip-version-check', '--quiet', 'pymysql[rsa]')) -ne 0) {
    throw 'Falha ao instalar o pymysql (sem internet ou proxy?).'
}
if (-not (Test-Import 'import pymysql')) { throw 'O pymysql foi instalado, mas não carrega.' }
if (-not (Test-Import 'from cryptography.hazmat.primitives.asymmetric import rsa')) {
    Write-Host 'Aviso: o Windows bloqueou o cryptography; conexões MySQL 8 sem SSL podem falhar (marque "Usar SSL").' -ForegroundColor Yellow
}

# 3) arquivos
New-Item -ItemType Directory -Force -Path $app, $bin | Out-Null
foreach ($f in 'my-gui\server.py', 'my-gui\wincred.py', 'my-gui\index.html', 'my-gui\my-gui.svg', 'my-gui\VERSION', 'windows\arqer.py', 'windows\my-gui.ico', 'windows\update.ps1', 'windows\uninstall.ps1', 'tools\import_dbeaver.py') {
    Copy-Item -LiteralPath (Join-Path $repo $f) -Destination $app -Force
}
# COMMIT: qual código está instalado; o app e o update.ps1 comparam com o main do GitHub.
if (-not $Commit -and (Test-Path -LiteralPath (Join-Path $repo '.git')) -and (Get-Command git -ErrorAction SilentlyContinue)) {
    $ErrorActionPreference = 'Continue'
    $Commit = [string](& git -C $repo rev-parse HEAD 2>$null)
    $ErrorActionPreference = 'Stop'
}
$Commit = $Commit.Trim()
if ($Commit -match '^[0-9a-f]{40}$') {
    Set-Content -LiteralPath (Join-Path $app 'COMMIT') -Value $Commit -Encoding Ascii
} else {
    Remove-Item -LiteralPath (Join-Path $app 'COMMIT') -Force -ErrorAction SilentlyContinue
}
Copy-Item -LiteralPath (Join-Path $repo 'windows\arqer.cmd') -Destination $bin -Force
# arqer.ps1: no PowerShell evita a pergunta "Finalizar o arquivo em lotes (S/N)?" após um Ctrl+C no mycli.
# Só é instalado se a política de execução deixar rodar scripts; senão o PowerShell usa o arqer.cmd.
if ((Get-UserPolicy) -in 'Restricted', 'AllSigned') {
    Remove-Item -LiteralPath (Join-Path $bin 'arqer.ps1') -Force -ErrorAction SilentlyContinue
} else {
    Copy-Item -LiteralPath (Join-Path $repo 'windows\arqer.ps1') -Destination $bin -Force
}
Get-ChildItem -LiteralPath $app, $bin -File | Unblock-File   # tira a marca "baixado da internet", se houver

# 4) atalho no Menu Iniciar
$programs = [Environment]::GetFolderPath('Programs')   # vazio se a pasta do Menu Iniciar não existir
if (-not $programs -and -not $NoShortcut) { Write-Host 'Aviso: pasta do Menu Iniciar não encontrada; atalho não criado.' -ForegroundColor Yellow }
if ($programs -and -not $NoShortcut) {
    $lnk = Join-Path $programs 'Arqer DB.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $s = $shell.CreateShortcut($lnk)
    $s.TargetPath = $vpyw
    $s.Arguments = '-I "' + (Join-Path $app 'server.py') + '"'
    $s.WorkingDirectory = $app
    $s.IconLocation = (Join-Path $app 'my-gui.ico') + ',0'
    $s.Description = 'Arqer DB: cliente MySQL leve (mycli em janela)'
    $s.Save()
    $u = $shell.CreateShortcut((Join-Path $programs 'Atualizar Arqer DB.lnk'))
    $u.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $u.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $app 'update.ps1') + '" pause'
    $u.WorkingDirectory = $app
    $u.IconLocation = (Join-Path $app 'my-gui.ico') + ',0'
    $u.Description = 'Baixa e instala a versão mais nova do Arqer DB'
    $u.Save()
    Write-Host "Atalhos criados: Menu Iniciar > Arqer DB e Atualizar Arqer DB"

    # Configurações > Aplicativos: desinstalar como qualquer programa (registro do usuário, sem administrador)
    $uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ArqerDB'
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $verNow = (Get-Content -LiteralPath (Join-Path $app 'VERSION') -TotalCount 1).Trim()
    New-Item -Path $uk -Force | Out-Null
    $props = @{
        DisplayName = 'Arqer DB'; DisplayIcon = (Join-Path $app 'my-gui.ico'); Publisher = 'Arqer DB'
        DisplayVersion = $(if ($Commit) { "$verNow ($($Commit.Substring(0, 7)))" } else { $verNow })
        InstallLocation = $InstallDir; URLInfoAbout = 'https://github.com/fdemarque/arqer-db'
        UninstallString = "`"$ps`" -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $app 'uninstall.ps1')`" -InstallDir `"$InstallDir`" -Pause"
    }
    foreach ($k in $props.Keys) { Set-ItemProperty -LiteralPath $uk -Name $k -Value $props[$k] }
    foreach ($k in 'NoModify', 'NoRepair') { Set-ItemProperty -LiteralPath $uk -Name $k -Value 1 -Type DWord }
}

# 5) PATH
$other = Get-Command arqer -ErrorAction SilentlyContinue | Where-Object { $_.Source -and -not $_.Source.StartsWith($bin, [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
if ($other) { Write-Host "Aviso: já existe outro comando 'arqer' ($($other.Source)); ele pode ter prioridade." -ForegroundColor Yellow }
if (-not $NoPath) {
    if (Add-UserPath $bin) { Write-Host "Adicionei $bin ao PATH do usuário — abra um terminal novo." }
}

# 6) navegador
if (-not (Find-Browser)) { Write-Host 'Aviso: Chrome/Edge/Brave não encontrado; a janela vai abrir no navegador padrão.' -ForegroundColor Yellow }

$ver = (Get-Content -LiteralPath (Join-Path $app 'VERSION') -TotalCount 1).Trim()
Write-Host ''
Write-Host "Pronto! Arqer DB v$ver instalado em $InstallDir" -ForegroundColor Green
Write-Host 'Próximos passos:'
Write-Host '  1) arqer     (num terminal novo; ou Menu Iniciar > Arqer DB)'
Write-Host '  2) clique em ＋ para adicionar sua primeira conexão'
Write-Host 'Para atualizar: botão "⬆ Atualizar" no app, Menu Iniciar > Atualizar Arqer DB ou "arqer --update".'
}

$code = 0
try {
    Install-MyGui
} catch {
    Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
    $code = 1
} finally {
    if (Test-DoubleClick) { Read-Host 'Pressione Enter para fechar' | Out-Null }
}
exit $code
