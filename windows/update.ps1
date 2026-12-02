# Arqer DB - instala ou atualiza direto do GitHub (nao precisa de git).
#
# Primeira instalacao, no PowerShell:
#   irm https://raw.githubusercontent.com/fdemarque/arqer-db/main/windows/update.ps1 | iex
# Atualizar: botao "Atualizar" no app, Menu Iniciar > "Atualizar Arqer DB" ou "arqer --update".
#
# Pergunta ao GitHub qual e o commit mais novo do main, compara com o instalado (app\COMMIT) e,
# se houver novidade, baixa o codigo desse commit (.zip, HTTPS) e roda o windows\install.ps1 dele.
# Conexoes, senhas, abas e historico ficam onde estao.
#
# So ASCII de proposito: roda igual pelo "irm | iex" e pelo PowerShell 5.1 (que le arquivo sem
# BOM como ANSI). Variaveis opcionais: ARQERDB_DIR (pasta da instalacao), ARQERDB_FORCE=1
# (reinstala mesmo ja estando na versao mais nova), ARQERDB_NOSHORTCUT=1 e ARQERDB_NOPATH=1
# (nao mexe no Menu Iniciar nem no PATH). Argumento "pause": espera um Enter no fim
# (usado pelo atalho do Menu Iniciar, para a janela nao sumir antes de dar para ler).

$ArqerDbPause = $args -contains 'pause'
$ArqerDbCode = 0
try {
    & {
        $ErrorActionPreference = 'Stop'
        $ProgressPreference = 'SilentlyContinue'  # com a barra de progresso o download do PS 5.1 fica muito lento
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $repo = 'fdemarque/arqer-db'
        $dir = if ($env:ARQERDB_DIR) { $env:ARQERDB_DIR } else { Join-Path $env:LOCALAPPDATA 'Programs\arqer-db' }
        $ua = @{ 'User-Agent' = 'arqer-db-updater' }

        Write-Host 'Arqer DB: procurando a versao mais nova...' -ForegroundColor Cyan
        $info = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/commits/main" -Headers $ua -UseBasicParsing
        $sha = [string]$info.sha
        if ($sha -notmatch '^[0-9a-f]{40}$') { throw 'Resposta inesperada do GitHub.' }
        $cur = ''
        $cf = Join-Path $dir 'app\COMMIT'
        if (Test-Path -LiteralPath $cf) { $cur = ([string](Get-Content -LiteralPath $cf -TotalCount 1)).Trim() }
        if ($cur -eq $sha -and -not $env:ARQERDB_FORCE) {
            Write-Host "Voce ja esta na versao mais nova ($($sha.Substring(0, 7)))." -ForegroundColor Green
            return
        }

        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('arqerdb-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmp | Out-Null
        try {
            $zip = Join-Path $tmp 'src.zip'
            Write-Host "Baixando a versao $($sha.Substring(0, 7))..."
            Invoke-WebRequest -Uri "https://github.com/$repo/archive/$sha.zip" -OutFile $zip -Headers $ua -UseBasicParsing
            Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'src')
            $src = Get-ChildItem -LiteralPath (Join-Path $tmp 'src') -Directory | Select-Object -First 1
            $inst = if ($src) { Join-Path $src.FullName 'windows\install.ps1' } else { '' }
            if (-not $inst -or -not (Test-Path -LiteralPath $inst)) { throw 'O pacote baixado nao tem o instalador.' }
            $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            $extra = @()
            if ($env:ARQERDB_NOSHORTCUT) { $extra += '-NoShortcut' }
            if ($env:ARQERDB_NOPATH) { $extra += '-NoPath' }
            & $ps -NoProfile -ExecutionPolicy Bypass -File $inst -InstallDir $dir -Commit $sha @extra
            if ($LASTEXITCODE -ne 0) { throw "O instalador terminou com erro ($LASTEXITCODE)." }
        } finally {
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
} catch {
    Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Sem internet ou atras de proxy? Tente de novo mais tarde.'
    $ArqerDbCode = 1
} finally {
    if ($ArqerDbPause) { Read-Host 'Pressione Enter para fechar' | Out-Null }
}
# "exit" so quando roda como arquivo: pelo "irm | iex" fecharia o PowerShell do usuario.
if ($PSCommandPath) { exit $ArqerDbCode }
