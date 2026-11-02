<#
.SYNOPSIS
  Repõe os dados da demo na org: reconstrói o histórico do Passo 3 com a data de hoje, recarrega-o e recalcula o risco.

.DESCRIPTION
  Os sinais de risco contam "dias desde", por isso um histórico carregado noutro dia deriva: o Controlo começa a alertar,
  as propostas apresentadas expiram e os emails da demo envelhecem. Este script faz, por ordem, o que docs/demo.md
  descreve:
    1. lê o armazenamento de dados (DataStorageMB) e pára se a recarga puder passar o limite (4,5 MB usados, regra do
       Fábio): enquanto não esvaziares a Reciclagem, o histórico apagado continua a contar (~1,7 MB);
    2. reconstrói data/passo3 com a data pedida (scripts/passo3/build_historico.py);
    3. apaga o histórico anterior (0-limpar.apex) e carrega os scripts seguintes por ordem, os emails da demo incluídos;
    4. corre o lote de risco (LOBA_RiskScoringBatch): risco, nível e motivos, depois os alertas dos negócios Alto.
  Só apaga e recria o histórico simulado (oportunidades "Histórico simulado (Passo 3)", contactos @exemplo.invalid e os
  emails com eles); contas, catálogo, utilizadores e configuração ficam. Nunca apaga nada de forma permanente: no fim,
  esvazia tu a Reciclagem para libertar o armazenamento.

  Corre como o administrador que tem o conjunto de permissões LOBA_Carga_Dados (o Fábio). Pede confirmação antes de
  apagar, a não ser com -Sim.

.EXAMPLE
  .\scripts\demo\Repor-Demo.ps1                              # hoje, na org por defeito, com confirmação
  .\scripts\demo\Repor-Demo.ps1 -Data 2026-11-20 -Org lobite -Sim
  npm run demo:reset
#>
param(
  [string]$Data = (Get-Date -Format 'yyyy-MM-dd'),
  [string]$Org = '',
  [double]$LimiteMB = 4.5,
  [double]$RecargaMB = 1.7,
  [switch]$Sim
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $raiz

$orgArgs = @()
if ($Org -ne '') { $orgArgs = @('--target-org', $Org) }

function Invoke-SfJson([string[]]$argumentos) {
  # In Windows PowerShell 5.1 a native command's stderr is an error record: never stop on it.
  $ErrorActionPreference = 'Continue'
  $saida = & sf @argumentos --json 2>$null | Out-String
  try {
    return $saida | ConvertFrom-Json
  } catch {
    return [pscustomobject]@{ status = 1; message = $saida }
  }
}

function Get-Armazenamento {
  $limites = Invoke-SfJson (@('org', 'list', 'limits') + $orgArgs)
  return @($limites.result) | Where-Object { $_.name -eq 'DataStorageMB' } | Select-Object -First 1
}

function Invoke-Apex([string]$ficheiro) {
  $nome = Split-Path $ficheiro -Leaf
  $r = Invoke-SfJson (@('apex', 'run', '--file', $ficheiro) + $orgArgs)
  if ($r.status -ne 0 -or -not $r.result.success) {
    $motivo = $r.message
    if ($r.result) {
      $motivo = (@($r.result.compileProblem, $r.result.exceptionMessage) | Where-Object { $_ }) -join ' '
    }
    Write-Host "  $nome falhou: $motivo" -ForegroundColor Red
    Write-Host '  Cada script é uma transação: o que falhou não ficou na org. Corrige e volta a correr este script.' -ForegroundColor Red
    exit 1
  }
  $linhas = @([regex]::Matches([string]$r.result.logs, 'RESULT ([^\r\n|]*)') | ForEach-Object { $_.Groups[1].Value.Trim() })
  $resumo = ''
  if ($linhas.Count -gt 0) { $resumo = ': ' + ($linhas -join '; ') }
  Write-Host "  $nome$resumo"
}

if ($Data -notmatch '^\d{4}-\d{2}-\d{2}$') {
  Write-Host "Data inválida: $Data (usa AAAA-MM-DD)." -ForegroundColor Red
  exit 1
}

# ─── 1. Armazenamento ─────────────────────────────────────────────────
$antes = Get-Armazenamento
if (-not $antes) {
  Write-Host 'Não consegui ler os limites da org (sf org list limits). Tens sessão iniciada na org certa?' -ForegroundColor Red
  exit 1
}
$usadoMB = [double]$antes.max - [double]$antes.remaining
Write-Host ("Armazenamento de dados: {0} de {1} MB usados." -f $usadoMB, $antes.max)
if ($usadoMB + $RecargaMB -gt $LimiteMB) {
  Write-Host ("Parei: com a recarga (~{0} MB enquanto o histórico antigo estiver na Reciclagem) passaria os {1} MB." -f $RecargaMB, $LimiteMB) -ForegroundColor Red
  Write-Host 'Apaga as corridas antigas em Setup → Testing Center e esvazia a Reciclagem; depois volta a correr.' -ForegroundColor Red
  exit 1
}

if (-not $Sim) {
  Write-Host "Vou apagar o histórico simulado do Passo 3 na org e recarregá-lo com a data $Data."
  $resposta = Read-Host 'Escreve SIM para continuar'
  if ($resposta -ne 'SIM') {
    Write-Host 'Nada foi feito.'
    exit 0
  }
}

# ─── 2. Reconstruir o histórico para o dia ────────────────────────────
Write-Host "`nA reconstruir o histórico para $Data..."
& python -I scripts/passo3/build_historico.py data/passo1/contas-exemplo.json data/passo2/catalogo.json data/passo3 $Data
if ($LASTEXITCODE -ne 0) {
  Write-Host 'O gerador falhou: a org não foi tocada.' -ForegroundColor Red
  exit 1
}

# ─── 3. Apagar e recarregar ───────────────────────────────────────────
$scripts = @(Get-ChildItem 'data/passo3/apex' -Filter '*.apex' |
    Where-Object { $_.Name -match '^\d+-' } |
    Sort-Object { [int]($_.Name -split '-')[0] })
Write-Host "`nA recarregar ($($scripts.Count) scripts, o primeiro apaga o histórico anterior)..."
foreach ($s in $scripts) {
  Invoke-Apex $s.FullName
}

# ─── 4. Risco e alertas ───────────────────────────────────────────────
Write-Host "`nA calcular o risco (lote LOBA_RiskScoringBatch; os alertas abrem no fim do lote)..."
$risco = Join-Path ([IO.Path]::GetTempPath()) 'loba-risco.apex'
# ASCII: Windows PowerShell 5.1 writes UTF8 with a BOM, which the Apex compiler refuses.
Set-Content -Path $risco -Encoding Ascii -Value 'Database.executeBatch(new LOBA_RiskScoringBatch(), 200);'
Invoke-Apex $risco
Remove-Item $risco -ErrorAction SilentlyContinue

$depois = Get-Armazenamento
if ($depois) {
  Write-Host ("`nArmazenamento de dados: {0} de {1} MB usados (o histórico apagado conta até esvaziares a Reciclagem)." -f ([double]$depois.max - [double]$depois.remaining), $depois.max)
}
Write-Host @"

Feito. Antes da demo:
  - espera uns 10 minutos pelo índice de pesquisa (a pesquisa por nome dos agentes usa-o);
  - esvazia a Reciclagem (App Launcher → Reciclagem → Esvaziar) para libertar o armazenamento;
  - confere o risco: 6 Alto, 10 Médio, 14 Baixo; Grande Real Alto 60; A Brasileira 0 (docs/demo.md);
  - os alertas novos notificam o Ricardo; o email ALERTA segue às +6 h e a escalada ao gestor às +24 h, se ninguém tratar.
  - data/passo3 mudou com a nova data: não é preciso fazer commit para a demo.
"@
