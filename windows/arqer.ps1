# arqer - Arqer DB, cliente MySQL leve (versao Windows). Veja windows\arqer.py.
# No PowerShell este arquivo tem prioridade sobre o arqer.cmd: sem a pergunta "Finalizar o arquivo em lotes?".
$py = "$PSScriptRoot\..\venv\Scripts\python.exe"
if (-not (Test-Path -LiteralPath $py)) {
    [Console]::Error.WriteLine('Arqer DB: instalacao incompleta (falta o Python da instalacao). Rode o install.cmd de novo.')
    exit 1
}
& $py -I "$PSScriptRoot\..\app\arqer.py" @args
exit $LASTEXITCODE
