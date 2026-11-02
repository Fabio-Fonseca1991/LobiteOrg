<#
.SYNOPSIS
  Corre os testes dos agentes LOBA (Testing Center) várias vezes e mostra os casos instáveis.

.DESCRIPTION
  Cada resposta é avaliada por um LLM, por isso um caso que passa uma vez pode falhar na seguinte. Este script corre
  as baterias de testes N vezes (ou sem parar, com -Infinito, até Ctrl+C), guarda o JSON de cada corrida e escreve,
  depois de cada ronda, um resumo com a taxa de sucesso de cada caso: tópico, ações e resposta.

  Não escreve nada na org além dos resultados dos testes (os casos só preparam resumos, nunca gravam). Esses resultados
  ocupam armazenamento de dados (~1,2 MB por ronda das 4 baterias, ~0,3 MB por bateria; a org tem 5 MB): antes de cada
  bateria o script lê o limite DataStorageMB e pára se restar -ReservaMB ou menos (1 MB por defeito, o limite do Fábio
  é 4,5 MB usados). Depois de guardar o JSON, apaga as corridas antigas em Setup → Testing Center.
  Antes: reconstrói e recarrega o histórico do Passo 3 com a data do dia e espera uns minutos pelo índice de pesquisa.

.EXAMPLE
  .\scripts\testes\Testar-Agentes.ps1 -Criar -Rondas 1     # publica as 4 baterias na org e corre-as uma vez
  .\scripts\testes\Testar-Agentes.ps1 -Rondas 5            # 5 rondas das 4 baterias
  .\scripts\testes\Testar-Agentes.ps1 -Infinito            # sem parar, até Ctrl+C (o resumo fica sempre atualizado)
  .\scripts\testes\Testar-Agentes.ps1 -Agente Quotation -Rondas 3
  .\scripts\testes\Testar-Agentes.ps1 -Apex -Rondas 0      # só os testes Apex
#>
param(
  [int]$Rondas = 3,
  [switch]$Infinito,
  [ValidateSet('Ambos', 'Comercial', 'Quotation')]
  [string]$Agente = 'Ambos',
  [switch]$Criar,
  [switch]$Apex,
  [string]$Org = '',
  [int]$EsperaMinutos = 40,
  [int]$ReservaMB = 1
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $raiz

$baterias = @(
  @{ Api = 'LOBA_Agente_Comercial_Testes'; Spec = 'specs/LOBA_Agente_Comercial-testSpec.yaml'; Agente = 'Comercial' },
  @{ Api = 'LOBA_Agente_Comercial_Variacoes'; Spec = 'specs/LOBA_Agente_Comercial_Variacoes-testSpec.yaml'; Agente = 'Comercial' },
  @{ Api = 'LOBA_Quotation_Manager_Testes'; Spec = 'specs/LOBA_Quotation_Manager-testSpec.yaml'; Agente = 'Quotation' },
  @{ Api = 'LOBA_Quotation_Manager_Variacoes'; Spec = 'specs/LOBA_Quotation_Manager_Variacoes-testSpec.yaml'; Agente = 'Quotation' }
) | Where-Object { $Agente -eq 'Ambos' -or $_.Agente -eq $Agente }

$orgArgs = @()
if ($Org -ne '') { $orgArgs = @('--target-org', $Org) }

$pasta = Join-Path $raiz ('resultados-testes\' + (Get-Date -Format 'yyyy-MM-dd_HHmm'))
New-Item -ItemType Directory -Force -Path $pasta | Out-Null
Write-Host "Resultados em $pasta"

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

# ─── Testes Apex (uma vez) ────────────────────────────────────────────
if ($Apex) {
  Write-Host "`nTestes Apex (todos os testes locais, pode demorar 10 a 20 minutos)..."
  $apexJson = Invoke-SfJson (@('apex', 'run', 'test', '--test-level', 'RunLocalTests', '--wait', '60', '--code-coverage') + $orgArgs)
  $apexJson | ConvertTo-Json -Depth 30 | Set-Content -Encoding UTF8 (Join-Path $pasta 'apex.json')
  $s = $apexJson.result.summary
  if ($s) {
    Write-Host ("Apex: {0} testes, {1} passaram, {2} falharam, cobertura {3}" -f $s.testsRan, $s.passing, $s.failing, $s.testRunCoverage)
    foreach ($t in @($apexJson.result.tests | Where-Object { $_.Outcome -ne 'Pass' })) {
      Write-Host ("  FALHOU {0}.{1}: {2}" -f $t.ApexClass.Name, $t.MethodName, $t.Message) -ForegroundColor Red
    }
  } else {
    Write-Host "Apex: sem resumo. Ver $pasta\apex.json" -ForegroundColor Yellow
  }
}

# ─── Publicar as baterias na org ──────────────────────────────────────
if ($Criar) {
  foreach ($b in $baterias) {
    Write-Host "A publicar $($b.Api) a partir de $($b.Spec)..."
    $r = Invoke-SfJson (@('agent', 'test', 'create', '--spec', $b.Spec, '--api-name', $b.Api, '--force-overwrite') + $orgArgs)
    if ($r.status -ne 0) { Write-Host "  Falhou: $($r.message)" -ForegroundColor Red }
  }
}

# ─── Rondas ───────────────────────────────────────────────────────────
$casos = @{}   # chave "bateria#numero" -> contagens

function Add-Resultado($bateria, $caso) {
  $numero = [int]$(if ($caso.testNumber) { $caso.testNumber } else { $caso.number })
  $chave = "$bateria#$numero"
  if (-not $casos.ContainsKey($chave)) {
    $casos[$chave] = [pscustomobject]@{
      Bateria = $bateria; Numero = $numero; Frase = $caso.inputs.utterance
      Corridas = 0; Topico = 0; Acoes = 0; Resposta = 0; TopicoN = 0; AcoesN = 0; RespostaN = 0
      UltimaFalha = ''
    }
  }
  $c = $casos[$chave]
  $c.Corridas++
  foreach ($m in @($caso.testResults)) {
    $passou = ($m.result -eq 'PASS')
    switch ($m.name) {
      # Testing Center renamed the metrics in its results (2026-11): both names are counted.
      { $_ -in 'topic_sequence_match', 'topic_assertion' } { $c.TopicoN++; if ($passou) { $c.Topico++ } }
      { $_ -in 'action_sequence_match', 'actions_assertion' } { $c.AcoesN++; if ($passou) { $c.Acoes++ } }
      { $_ -in 'bot_response_rating', 'output_validation' } { $c.RespostaN++; if ($passou) { $c.Resposta++ } }
    }
    if (-not $passou) {
      $explicacao = "$($m.metricExplainability)"
      if ($explicacao.Length -gt 300) { $explicacao = $explicacao.Substring(0, 300) + '…' }
      $c.UltimaFalha = "$($m.name): esperado «$($m.expectedValue)», obtido «$($m.actualValue)» $explicacao"
    }
  }
}

function Write-Resumo([int]$ronda) {
  $linhas = $casos.Values | Sort-Object Bateria, Numero
  $linhas | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $pasta 'resumo.csv')
  $md = @("# Testes dos agentes · $ronda ronda(s)", '', "Pasta: $pasta", '')
  foreach ($grupo in ($linhas | Group-Object Bateria)) {
    $t = ($grupo.Group | Measure-Object Topico -Sum).Sum; $tn = ($grupo.Group | Measure-Object TopicoN -Sum).Sum
    $a = ($grupo.Group | Measure-Object Acoes -Sum).Sum; $an = ($grupo.Group | Measure-Object AcoesN -Sum).Sum
    $r = ($grupo.Group | Measure-Object Resposta -Sum).Sum; $rn = ($grupo.Group | Measure-Object RespostaN -Sum).Sum
    $md += "## $($grupo.Name)"
    $md += ''
    $md += "Tópico $t/$tn · Ações $a/$an · Resposta $r/$rn"
    $md += ''
    $instaveis = @($grupo.Group | Where-Object { $_.Topico -lt $_.TopicoN -or $_.Acoes -lt $_.AcoesN -or $_.Resposta -lt $_.RespostaN })
    if ($instaveis.Count -eq 0) {
      $md += 'Todos os casos passaram em todas as corridas.'
    } else {
      $md += '| Nº | Frase | Tópico | Ações | Resposta | Última falha |'
      $md += '| -- | ----- | ------ | ----- | -------- | ------------ |'
      foreach ($c in $instaveis) {
        $falha = ($c.UltimaFalha -replace '\|', '/' -replace "`r?`n", ' ')
        $md += "| $($c.Numero) | $($c.Frase) | $($c.Topico)/$($c.TopicoN) | $($c.Acoes)/$($c.AcoesN) | $($c.Resposta)/$($c.RespostaN) | $falha |"
      }
    }
    $md += ''
  }
  $md -join "`n" | Set-Content -Encoding UTF8 (Join-Path $pasta 'resumo.md')
}

$ronda = 0
while ($Infinito -or $ronda -lt $Rondas) {
  $ronda++
  Write-Host "`n═══ Ronda $ronda ═══"
  foreach ($b in $baterias) {
    $limites = Invoke-SfJson (@('org', 'list', 'limits') + $orgArgs)
    $dados = @($limites.result) | Where-Object { $_.name -eq 'DataStorageMB' } | Select-Object -First 1
    if ($dados -and [int]$dados.remaining -le $ReservaMB) {
      Write-Host ("Armazenamento de dados: restam {0} de {1} MB. Parei antes de {2}: apaga as corridas antigas no Testing Center." -f $dados.remaining, $dados.max, $b.Api) -ForegroundColor Red
      Write-Resumo $ronda
      exit 1
    }
    Write-Host "A correr $($b.Api)..."
    $run = Invoke-SfJson (@('agent', 'test', 'run', '--api-name', $b.Api, '--wait', "$EsperaMinutos") + $orgArgs)
    $runId = $run.result.runId
    if (-not $runId) {
      Write-Host "  Não arrancou: $($run.message)" -ForegroundColor Red
      continue
    }
    $res = Invoke-SfJson (@('agent', 'test', 'results', '--job-id', $runId) + $orgArgs)
    $res | ConvertTo-Json -Depth 30 | Set-Content -Encoding UTF8 (Join-Path $pasta "$($b.Api)-ronda$ronda.json")
    $testCases = @($res.result.testCases)
    if ($testCases.Count -eq 0) {
      Write-Host "  Sem resultados (estado: $($res.result.status)). Ver o JSON na pasta." -ForegroundColor Yellow
      continue
    }
    $ok = 0
    foreach ($caso in $testCases) {
      Add-Resultado $b.Api $caso
      if (@($caso.testResults | Where-Object { $_.result -ne 'PASS' }).Count -eq 0) { $ok++ }
    }
    $cor = if ($ok -eq $testCases.Count) { 'Green' } else { 'Yellow' }
    Write-Host ("  {0}/{1} casos passaram em tudo" -f $ok, $testCases.Count) -ForegroundColor $cor
  }
  Write-Resumo $ronda
  Write-Host "Resumo: $pasta\resumo.md"
}
