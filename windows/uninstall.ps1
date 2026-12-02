#requires -Version 5.1
<#
  Remove o Arqer DB do Windows: Configurações > Aplicativos > Arqer DB > Desinstalar,
  ou uninstall.cmd (na raiz do repositório). Também fica em app\uninstall.ps1 na instalação.

  Apaga a instalação, os atalhos do Menu Iniciar, a entrada em Aplicativos e a do PATH. Mantém as
  conexões (~\.myclirc) e as senhas (Gerenciador de Credenciais) e, sem -RemoveData, também as abas,
  o histórico e o perfil do navegador (%LOCALAPPDATA%\arqer-db).
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\arqer-db'),
    [switch]$RemoveData,  # apaga também %LOCALAPPDATA%\arqer-db (abas, histórico, perfil do navegador)
    [switch]$Pause        # espera um Enter no fim (aberto por Configurações > Aplicativos)
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath ([IO.Path]::GetTempPath())   # este script pode estar dentro da pasta que vai ser apagada
$bin = Join-Path $InstallDir 'bin'
$data = Join-Path $env:LOCALAPPDATA 'arqer-db'

function Remove-UserPath([string]$Dir) {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    try {
        if ($key.GetValueNames() -notcontains 'Path') { return }
        $raw = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $parts = @($raw -split ';' | Where-Object { $_ -ne '' })
        $keep = @($parts | Where-Object { $_.TrimEnd('\') -ne $Dir.TrimEnd('\') })
        if ($keep.Count -eq $parts.Count) { return }
        $key.SetValue('Path', ($keep -join ';'), $key.GetValueKind('Path'))
    } finally { $key.Close() }
    [Environment]::SetEnvironmentVariable('MY_GUI_INSTALL', '1', 'User')
    [Environment]::SetEnvironmentVariable('MY_GUI_INSTALL', $null, 'User')
    Write-Host "Removido do PATH: $Dir"
}

# 1) encerra o servidor da janela e os mycli abertos por esta instalação (senão os arquivos ficam presos)
# O python.exe do venv é só um lançador: o processo de verdade é o Python base com a mesma linha
# de comando, por isso procura também pelos arquivos da instalação na linha de comando.
$venv = (Join-Path $InstallDir 'venv\').ToLower()
$app = (Join-Path $InstallDir 'app\').ToLower()
Get-CimInstance Win32_Process -Filter "Name='python.exe' or Name='pythonw.exe'" |
    Where-Object { ($_.ExecutablePath -and $_.ExecutablePath.ToLower().StartsWith($venv)) -or
                   ($_.CommandLine -and $_.CommandLine.ToLower().Contains($app)) } |
    ForEach-Object {
        Write-Host "Encerrando processo $($_.ProcessId) ($($_.Name))"
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
Start-Sleep -Milliseconds 500

# 2) atalho, PATH e arquivos
$programs = [Environment]::GetFolderPath('Programs')   # vazio se a pasta do Menu Iniciar não existir
# Só o que aponta para ESTA instalação: desinstalar uma cópia de teste (-InstallDir) não pode
# levar os atalhos nem a entrada em Aplicativos da instalação de verdade.
$mine = $InstallDir.TrimEnd('\').ToLower() + '\'
if ($programs) {
    $shell = New-Object -ComObject WScript.Shell
    foreach ($n in 'Arqer DB.lnk', 'Atualizar Arqer DB.lnk') {
        $lnk = Join-Path $programs $n
        if (-not (Test-Path -LiteralPath $lnk)) { continue }
        $s = $shell.CreateShortcut($lnk)
        if ("$($s.TargetPath) $($s.Arguments)".ToLower().Contains($mine)) { Remove-Item -LiteralPath $lnk -Force }
    }
}
Remove-UserPath $bin
$uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ArqerDB'
$entry = Get-ItemProperty -LiteralPath $uk -ErrorAction SilentlyContinue
if ($entry -and ([string]$entry.InstallLocation).TrimEnd('\').ToLower() + '\' -eq $mine) { Remove-Item -LiteralPath $uk -Recurse -Force }
if (Test-Path -LiteralPath $InstallDir) {
    try { Remove-Item -LiteralPath $InstallDir -Recurse -Force } catch {
        Write-Host "Não consegui apagar tudo em $InstallDir ($($_.Exception.Message))." -ForegroundColor Red
        Write-Host 'Feche os terminais com o mycli aberto e desinstale de novo.'
        if ($Pause) { Read-Host 'Pressione Enter para fechar' | Out-Null }
        exit 1
    }
    Write-Host "Apagado: $InstallDir"
}
if ($RemoveData -and (Test-Path -LiteralPath $data)) {
    Remove-Item -LiteralPath $data -Recurse -Force
    Write-Host "Apagado: $data"
}
Write-Host ''
Write-Host 'Arqer DB removido.' -ForegroundColor Green
Write-Host "Suas conexões continuam em $(Join-Path $HOME '.myclirc'), e as senhas no Gerenciador de Credenciais (Arqer DB:<alias>)."
if (-not $RemoveData -and (Test-Path -LiteralPath $data)) {
    Write-Host "Abas, histórico e perfil do navegador continuam em $data (use -RemoveData para apagar)."
}
if ($Pause) { Read-Host 'Pressione Enter para fechar' | Out-Null }
