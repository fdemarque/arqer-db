#requires -Version 5.1
<#
  Banco de demonstração do plano de execução: um MySQL 8.4 num container Docker (versão Windows do demo-db.sh).
    tools\demo-db\demo-db.ps1 up      cria (ou religa) o banco e carrega os dados
    tools\demo-db\demo-db.ps1 down    apaga o container (e os dados)
    tools\demo-db\demo-db.ps1 reset   apaga e cria de novo
  Escuta só em 127.0.0.1:3398 (usuário root, senha demo, banco demo).
  Se o PowerShell recusar o script, rode:  powershell -ExecutionPolicy Bypass -File tools\demo-db\demo-db.ps1
#>
param([ValidateSet('up', 'down', 'reset')][string]$Action = 'up')
$ErrorActionPreference = 'Stop'
$Name = 'my-gui-demo'; $Port = 3398; $Pass = 'demo'; $Image = 'mysql:8.4'
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Write-Host 'Precisa do Docker instalado.'; exit 1 }

function Invoke-Docker([string[]]$Arguments) {
    # stderr junto da saída, sem o aviso de senha na linha de comando; devolve o código de saída
    $ErrorActionPreference = 'Continue'
    & docker @Arguments 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch 'Using a password' } | Out-Host
    return $LASTEXITCODE
}

function Wait-Ready {
    Write-Host -NoNewline 'Esperando o MySQL subir'
    $ErrorActionPreference = 'Continue'
    for ($i = 0; $i -lt 90; $i++) {
        & docker exec $Name mysql -uroot "-p$Pass" -e 'SELECT 1' 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Host ' ok'; return }
        Write-Host -NoNewline '.'; Start-Sleep -Seconds 2
    }
    Write-Host ''; Write-Host "O MySQL não respondeu. Veja: docker logs $Name"; exit 1
}

function Add-DemoAlias {
    $cfg = Join-Path $HOME '.myclirc'
    $lines = @()
    if (Test-Path -LiteralPath $cfg) {
        $lines = @([IO.File]::ReadAllLines($cfg, (New-Object Text.UTF8Encoding $false)))
        if ($lines | Where-Object { $_ -match '^\s*demo\s*=' }) { return }
    }
    $ok = Read-Host "Adicionar a conexão ""demo"" ao ~/.myclirc? [S/n]"
    if ($ok -match '^[nN]') {
        Write-Host "Para conectar: host 127.0.0.1, porta $Port, usuário root, senha $Pass, banco demo."
        return
    }
    $line = "demo = mysql://root:$Pass@127.0.0.1:$Port/demo?ssl=false"
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($l in $lines) { $list.Add($l) }
    $i = -1
    for ($j = 0; $j -lt $list.Count; $j++) { if ($list[$j].Trim() -eq '[alias_dsn]') { $i = $j; break } }
    if ($i -lt 0) { $list.Add(''); $list.Add('[alias_dsn]'); $i = $list.Count - 1 }
    $list.Insert($i + 1, $line)
    # UTF-8 sem BOM: com BOM a primeira seção do arquivo deixaria de ser reconhecida
    [IO.File]::WriteAllText($cfg, (($list -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
    Write-Host 'Conexão "demo" adicionada. No my-gui, clique em ⟳ ou reabra a janela para vê-la.'
}

function Start-Demo {
    $ErrorActionPreference = 'Continue'
    $exists = @(& docker ps -a --format '{{.Names}}') -contains $Name
    $ErrorActionPreference = 'Stop'
    if ($exists) {
        if ((Invoke-Docker @('start', $Name)) -ne 0) { exit 1 }
        Wait-Ready
    } else {
        if ((Invoke-Docker @('run', '-d', '--name', $Name, '-e', "MYSQL_ROOT_PASSWORD=$Pass", '-e', 'MYSQL_DATABASE=demo',
                              '-p', "127.0.0.1:${Port}:3306", $Image)) -ne 0) { exit 1 }
        Wait-Ready
        Write-Host 'Carregando os dados (uns 30 segundos)…'
        # docker cp em vez de pipe: o PowerShell 5.1 estragaria os acentos do seed.sql
        if ((Invoke-Docker @('cp', (Join-Path $PSScriptRoot 'seed.sql'), "${Name}:/tmp/seed.sql")) -ne 0) { exit 1 }
        if ((Invoke-Docker @('exec', $Name, 'sh', '-c', "mysql -uroot -p$Pass demo < /tmp/seed.sql")) -ne 0) { exit 1 }
    }
    Invoke-Docker @('exec', $Name, 'mysql', '-uroot', "-p$Pass", 'demo', '-N', '-e',
                    "SELECT CONCAT(table_name, ': ', table_rows, ' linhas (aprox.)') FROM information_schema.tables WHERE table_schema = 'demo'") | Out-Null
    Add-DemoAlias
    Write-Host 'Pronto. Abra tools\demo-db\consultas.sql no my-gui (conexão demo) e use Ctrl+E.'
}

function Remove-Demo {
    $ErrorActionPreference = 'Continue'
    & docker rm -f $Name 2>$null | Out-Null
    return $LASTEXITCODE -eq 0
}

switch ($Action) {
    'up' { Start-Demo }
    'down' { if (Remove-Demo) { Write-Host 'Banco de demonstração apagado.' } else { Write-Host 'Não havia banco de demonstração.' } }
    'reset' { Remove-Demo | Out-Null; Start-Demo }
}
