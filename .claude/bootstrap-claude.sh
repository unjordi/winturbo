#!/usr/bin/env bash
# bootstrap-claude.sh — "clona y listo": deja ESTE repo con el cerebro de Claude
# enlazado Y las piezas globales de la convención instaladas en tu máquina. Córrelo
# UNA vez tras `git clone`. Re-correrlo es seguro (idempotente).
#
# Hace (preocupaciones separadas que este script UNE al instalar):
#   (1) CEREBRO AUTOCONTENIDO: symlinkea ~/.claude/projects/<slug>/memory -> <repo>/.claude/memory
#   (2) GUARD DE LA NORMA DE GIT: instala .claude/hooks/git-branch-guard.sh en ~/.claude (hook global)
#   (3) RECORDATORIO DE DASHBOARD: instala .claude/hooks/recordar-dashboard.sh en ~/.claude (hook global)
#   (4) GUARD DE SQUASH: instala .claude/hooks/merge-squash-guard.sh en ~/.claude (hook global).
#       Global y no solo del repo porque los hooks de un repo se cargan SOLO si la sesión INICIA
#       en él: una sesión que "se muda" de folder a otro repo quedaría sin el candado de squash.
#   (5) DASHBOARD DEL CEREBRO: siembra dashboard_cerebro.md en la memoria GLOBAL (slug del HOME) si falta
#   (6) NORMA GLOBAL: inyecta "Documentación = reflejo de la realidad" en ~/.claude/CLAUDE.md del dev
# El know-how de la convención vive en el MEMORY.md del proyecto / en pisa_InfraestructuraDigital.
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET="$REPO/.claude/memory"
SLUG="$(printf '%s' "$REPO" | sed 's/[^a-zA-Z0-9]/-/g')"
PROJ_DIR="$HOME/.claude/projects/$SLUG"
LINK="$PROJ_DIR/memory"
GSET="$HOME/.claude/settings.json"

echo "repo : $REPO"
echo "slug : $SLUG"
mkdir -p "$PROJ_DIR" "$TARGET" "$HOME/.claude/hooks"

# Dependencia dura de los hooks: jq. Sin jq, el git-branch-guard falla ABIERTO (no bloquea).
# Los hooks corren bajo bash en todas las plataformas (en Windows: Git Bash, que trae bash +
# coreutils). Pero jq NO viene con Git for Windows: hay que instalarlo aparte.
if ! command -v jq >/dev/null 2>&1; then
    echo "ADVERTENCIA: 'jq' no está en el PATH. Los hooks del cerebro lo REQUIEREN (sin jq el"
    echo "  git-branch-guard falla abierto y no bloquea). Instálalo y re-corre este bootstrap:"
    echo "    macOS: brew install jq · Debian/Ubuntu: apt install jq · Windows: winget install jqlang.jq"
fi

# (1) CEREBRO — enlazar memory (idempotente)
if [ -L "$LINK" ] && [ "$(readlink "$LINK")" = "$TARGET" ]; then
    echo "ok: cerebro ya enlazado"
else
    [ -e "$LINK" ] || [ -L "$LINK" ] && mv "$LINK" "$LINK.bak-$(date +%Y%m%d%H%M%S)" && echo "warn: memory previo respaldado"
    ln -s "$TARGET" "$LINK"
    echo "ok: cerebro enlazado ($LINK -> $TARGET)"
fi

# helper: registra un hook PreToolUse/Bash en el settings global si no está (idempotente)
register_hook() {  # $1 = comando del hook, $2 = patrón para detectar duplicado
    command -v jq >/dev/null 2>&1 || { echo "warn: jq no está; agrega el hook a $GSET a mano"; return; }
    [ -f "$GSET" ] || echo '{}' > "$GSET"
    local tmp; tmp="$(mktemp)"
    if jq --arg cmd "$1" --arg pat "$2" '
        .hooks = (.hooks // {}) | .hooks.PreToolUse = (.hooks.PreToolUse // []) |
        if any(.hooks.PreToolUse[]?; ([.hooks[]?.command] | join(" ")) | test($pat))
        then . else .hooks.PreToolUse += [{"matcher":"Bash","hooks":[{"type":"command","command":$cmd,"shell":"bash"}]}] end
      ' "$GSET" > "$tmp" 2>/dev/null && [ -s "$tmp" ]; then mv "$tmp" "$GSET"; else rm -f "$tmp"; echo "warn: no pude fusionar hook ($2)"; fi
}

# (2) GUARD
if [ -f "$REPO/.claude/hooks/git-branch-guard.sh" ]; then
    cp -f "$REPO/.claude/hooks/git-branch-guard.sh" "$HOME/.claude/hooks/git-branch-guard.sh"
    chmod +x "$HOME/.claude/hooks/git-branch-guard.sh"
    register_hook 'bash "$HOME/.claude/hooks/git-branch-guard.sh"' 'git-branch-guard'
    echo "ok: guard de la norma de git instalado (global)"
fi

# (3) RECORDATORIO DE DASHBOARD
if [ -f "$REPO/.claude/hooks/recordar-dashboard.sh" ]; then
    cp -f "$REPO/.claude/hooks/recordar-dashboard.sh" "$HOME/.claude/hooks/recordar-dashboard.sh"
    chmod +x "$HOME/.claude/hooks/recordar-dashboard.sh"
    register_hook 'bash "$HOME/.claude/hooks/recordar-dashboard.sh"' 'recordar-dashboard'
    echo "ok: recordatorio de dashboard instalado (global)"
fi

# (4) GUARD DE SQUASH — global para cubrir también sesiones nacidas fuera de este repo
if [ -f "$REPO/.claude/hooks/merge-squash-guard.sh" ]; then
    cp -f "$REPO/.claude/hooks/merge-squash-guard.sh" "$HOME/.claude/hooks/merge-squash-guard.sh"
    chmod +x "$HOME/.claude/hooks/merge-squash-guard.sh"
    register_hook 'bash "$HOME/.claude/hooks/merge-squash-guard.sh"' 'merge-squash-guard'
    echo "ok: guard de squash instalado (global)"
fi

# (5) DASHBOARD — sembrar en la memoria global (slug del HOME) si falta
HOME_SLUG="$(printf '%s' "$HOME" | sed 's/[^a-zA-Z0-9]/-/g')"
DASH="$HOME/.claude/projects/$HOME_SLUG/memory/dashboard_cerebro.md"
if [ ! -f "$DASH" ]; then
    mkdir -p "$(dirname "$DASH")"
    if [ -f "$REPO/.claude/hooks/dashboard_cerebro.template.md" ]; then
        cp "$REPO/.claude/hooks/dashboard_cerebro.template.md" "$DASH"
    else
        printf '# Dashboard del cerebro (memoria GLOBAL de esta compu)\n\n## Mapa\n## Infra clave\n## Cabos sueltos\n## Bitacora (mas reciente arriba)\n' > "$DASH"
    fi
    echo "ok: dashboard sembrado en $DASH"
fi

# (6) NORMA GLOBAL — documentación = reflejo de la realidad (en el CLAUDE.md global del dev)
GCLAUDE="$HOME/.claude/CLAUDE.md"
if [ -f "$GCLAUDE" ] && grep -q 'Documentación = reflejo de la realidad' "$GCLAUDE"; then
    echo "ok: norma doc-reflejo ya presente en el CLAUDE.md global"
else
    cat >> "$GCLAUDE" <<'NORMA'

## Documentación = reflejo de la realidad (norma dura, NO se pregunta)
Cuando cambia algo (config aplicada en vivo, decisión revertida, ruta, comportamiento real),
actualiza la doc que lo describe en la MISMA tanda (README, memoria, dashboard, comentarios).
No preguntes "¿actualizo la doc?": hazlo. Una doc que miente es peor que no tener doc. Y el orden
correcto SIEMPRE es revisar el estado real → editar, no al revés.
NORMA
    echo "ok: norma doc-reflejo agregada al CLAUDE.md global ($GCLAUDE)"
fi

echo "listo: cerebro + guards (git y squash) + recordatorio + dashboard + norma doc-reflejo."
