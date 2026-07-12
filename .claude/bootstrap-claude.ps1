#!/usr/bin/env pwsh
# bootstrap-claude.ps1 — "clona y listo" en Windows. Port de bootstrap-claude.sh.
# Los hooks del cerebro corren bajo BASH en todas las plataformas (decisión "bash en todos
# lados", sin drift .sh/.ps1). En Windows eso lo provee Git Bash (viene con Git for Windows).
# Este script: verifica bash + jq, enlaza el cerebro (symlink), instala los hooks .sh globales
# cableados con shell:bash, siembra el dashboard e inyecta la norma doc-reflejo.
# Correr UNA vez tras clonar:  pwsh -File .claude\bootstrap-claude.ps1
# NOTA: el symlink en Windows requiere Modo Desarrollador o consola como admin.
$ErrorActionPreference = 'Continue'

# ── Dependencias duras: bash + jq (los hooks las requieren; sin jq el guard falla abierto) ──
$bash = Get-Command bash -ErrorAction SilentlyContinue
if (-not $bash) {
  foreach ($p in @("$env:ProgramFiles\Git\bin\bash.exe","${env:ProgramFiles(x86)}\Git\bin\bash.exe","$env:LOCALAPPDATA\Programs\Git\bin\bash.exe")) {
    if (Test-Path $p) { $bash = $p; break }
  }
}
if (-not $bash) {
  Write-Host "ERROR: no encuentro 'bash'. Los hooks del cerebro corren bajo bash en todas las plataformas."
  Write-Host "  En Windows instala Git for Windows (trae Git Bash):  winget install Git.Git"
  Write-Host "  Luego re-corre: pwsh -File .claude\bootstrap-claude.ps1"
  exit 1
}
& bash -lc "command -v jq >/dev/null 2>&1"
if ($LASTEXITCODE -ne 0) {
  Write-Host "ADVERTENCIA: 'jq' no está disponible en bash. Los hooks lo REQUIEREN (sin jq el"
  Write-Host "  git-branch-guard falla abierto). Instálalo: winget install jqlang.jq  (o choco/scoop install jq)"
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Repo   = Split-Path -Parent $ScriptDir
$Target = Join-Path $Repo '.claude\memory'
$Slug   = ($Repo -replace '[^a-zA-Z0-9]','-')
$ProjDir = Join-Path $HOME ".claude\projects\$Slug"
$Link    = Join-Path $ProjDir 'memory'
$HooksDir = Join-Path $HOME '.claude\hooks'
$Gset    = Join-Path $HOME '.claude\settings.json'

Write-Host "repo : $Repo"
Write-Host "slug : $Slug"
New-Item -ItemType Directory -Force -Path $ProjDir,$Target,$HooksDir | Out-Null

# (1) CEREBRO — symlink
$linked = $false
if (Test-Path $Link) {
  $item = Get-Item $Link -Force
  if ($item.LinkType -eq 'SymbolicLink' -and $item.Target -eq $Target) { $linked = $true; Write-Host "ok: cerebro ya enlazado" }
}
if (-not $linked) {
  if (Test-Path $Link) { Move-Item $Link "$Link.bak-$(Get-Date -Format yyyyMMddHHmmss)" -Force }
  try { New-Item -ItemType SymbolicLink -Path $Link -Target $Target -ErrorAction Stop | Out-Null; Write-Host "ok: cerebro enlazado ($Link -> $Target)" }
  catch { Write-Host "WARN: no pude crear el symlink (activa Modo Desarrollador o corre como admin). El repo igual trae su .claude/." }
}

# helper: registra un hook PreToolUse/Bash global (con shell:bash) si no esta (idempotente)
function Register-Hook([string]$command, [string]$pattern) {
  if (Test-Path $Gset) { $s = Get-Content $Gset -Raw | ConvertFrom-Json -AsHashtable } else { $s = @{} }
  if (-not $s.ContainsKey('hooks')) { $s['hooks'] = @{} }
  if (-not $s['hooks'].ContainsKey('PreToolUse')) { $s['hooks']['PreToolUse'] = @() }
  $already = $false
  foreach ($e in @($s['hooks']['PreToolUse'])) { foreach ($h in @($e['hooks'])) { if ("$($h['command'])" -match $pattern) { $already = $true } } }
  if (-not $already) {
    $s['hooks']['PreToolUse'] = @($s['hooks']['PreToolUse']) + @{ matcher = 'Bash'; hooks = @(@{ type = 'command'; command = $command; shell = 'bash' }) }
    ($s | ConvertTo-Json -Depth 12) | Set-Content $Gset -Encoding utf8
  }
}

# (2) GUARD + (3) RECORDATORIO — instalar los hooks .sh globales, cableados con shell:bash
foreach ($name in @('git-branch-guard','recordar-dashboard')) {
  $src = Join-Path $Repo ".claude\hooks\$name.sh"
  if (Test-Path $src) {
    Copy-Item $src (Join-Path $HooksDir "$name.sh") -Force
    Register-Hook "bash `"`$HOME/.claude/hooks/$name.sh`"" $name
    Write-Host "ok: hook $name instalado (global, bash)"
  }
}

# (4) DASHBOARD — sembrar en la memoria global (slug del HOME) si falta
$HomeSlug = ($HOME -replace '[^a-zA-Z0-9]','-')
$Dash = Join-Path $HOME ".claude\projects\$HomeSlug\memory\dashboard_cerebro.md"
if (-not (Test-Path $Dash)) {
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Dash) | Out-Null
  $tmpl = Join-Path $Repo '.claude\hooks\dashboard_cerebro.template.md'
  if (Test-Path $tmpl) { Copy-Item $tmpl $Dash } else { "# Dashboard del cerebro (memoria GLOBAL de esta compu)`n`n## Mapa`n## Infra clave`n## Cabos sueltos`n## Bitacora (mas reciente arriba)" | Set-Content $Dash }
  Write-Host "ok: dashboard sembrado en $Dash"
}
# (5) NORMA GLOBAL — documentacion = reflejo de la realidad (en el CLAUDE.md global del dev)
$GClaude = Join-Path $HOME '.claude\CLAUDE.md'
$norma = @'

## Documentación = reflejo de la realidad (norma dura, NO se pregunta)
Cuando cambia algo (config aplicada en vivo, decisión revertida, ruta, comportamiento real),
actualiza la doc que lo describe en la MISMA tanda (README, memoria, dashboard, comentarios).
No preguntes "¿actualizo la doc?": hazlo. Una doc que miente es peor que no tener doc. Y el orden
correcto SIEMPRE es revisar el estado real → editar, no al revés.
'@
if ((Test-Path $GClaude) -and (Select-String -Path $GClaude -Pattern 'Documentación = reflejo de la realidad' -Quiet)) {
  Write-Host "ok: norma doc-reflejo ya presente en el CLAUDE.md global"
} else {
  Add-Content -Path $GClaude -Value $norma -Encoding utf8
  Write-Host "ok: norma doc-reflejo agregada al CLAUDE.md global ($GClaude)"
}
Write-Host "listo: cerebro + guard + recordatorio + dashboard + norma doc-reflejo (hooks bajo bash)."
