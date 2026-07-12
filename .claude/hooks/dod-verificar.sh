#!/usr/bin/env bash
# dod-verificar.sh — Stop hook: hace cumplir la DEFINICIÓN DE "LISTO" (norma mutua e inviolable).
#
# "LISTO" (terminado/funciona/en producción) solo es válido si se cumple UNA de dos:
#   (1) FUNCIONALIDAD CONFIRMADA por el usuario (o una prueba funcional acordada como suficiente), o
#   (2) AUTORIZACIÓN EXPRESA de cierre del usuario para ESA cosa concreta.
# "build+tests+memoria verdes" es VERIFICADO TÉCNICAMENTE: necesario, NO suficiente.
# "sigue/avanza" NO es "listo"; "revisamos en la mañana" ⇒ preview, no listo.
#
# El hook DISTINGUE el acto de habla:
#   - Lenguaje de ESTATUS/ESPERA (pido tu OK / te aviso / en preview / cuando reporte / ¿…?) → NO dispara.
#   - Lenguaje de CIERRE (quedó/está listo/terminado/mergeo/funciona/a la par) tras tocar CÓDIGO en
#     ESTE turno → exige build+tests + memoria + una MARCA CITADA de (1) o (2); si falta algo, BLOQUEA.
#
# "Este turno" = desde el último mensaje real del usuario (no un turno viejo de la ventana) → así los
# mensajes de puro estatus/propuesta no heredan el "código tocado" de turnos anteriores (mata los
# falsos positivos que erosionaban la autoridad del hook).
# stop_hook_active evita loops. Fail-open ante parseo. Requiere jq.
set -u
input=$(cat 2>/dev/null || true)
command -v jq >/dev/null 2>&1 || exit 0

active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)
[ "$active" = "true" ] && exit 0

tpath=$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)
{ [ -z "$tpath" ] || [ ! -f "$tpath" ]; } && exit 0

# Ventana amplia y luego recorte al TURNO ACTUAL (desde el último mensaje genuino del usuario:
# role=user con texto, NO un tool_result ni un system-reminder inyectado).
window=$(tail -n 1500 "$tpath" 2>/dev/null)
[ -z "$window" ] && exit 0

turn=$(printf '%s\n' "$window" | awk '
  { lines[NR]=$0 }
  ($0 ~ /"role":[ ]*"user"/ || $0 ~ /"type":[ ]*"user"/) && $0 !~ /tool_result/ && $0 !~ /tool_use_id/ { last=NR }
  END { start = (last ? last : 1); for (i=start; i<=NR; i++) print lines[i] }')
[ -z "$turn" ] && turn="$window"

# Último mensaje de texto del asistente (dentro del turno actual).
last=$(printf '%s\n' "$turn" | jq -rs '[.[] | select((.message.role // .type)=="assistant") | (.message.content[]? | select(.type=="text") | .text)] | last // ""' 2>/dev/null)
[ -z "$last" ] && exit 0

# ── ESCAPE: ¿el mensaje es ESTATUS/ESPERA/PROPUESTA (no un cierre)? → no dispares. ──
# Pide confirmación, avisa, deja en preview, pregunta, o habla de "listo" como concepto/definición.
STATUS_RE='con tu (ok|visto|aprobaci)|dime si|dime c[oó]mo|dime qu[eé]|te aviso|te muestro|cuando .{0,40}(reporte|termine|cierre|entre|merge)|en preview|a tu (revisi|qa)|para tu (revisi|qa|visto)|pendiente de tu|sin mergear|armado sin merge|no (lo |la )?mergeo|no cierro|no declaro|espero (tu|a que|el)|revisamos (en la ma|juntos|al rato|cuando)|si (ya |te )?(qued|late|parece)|¿[^?]{0,120}\?|definici[oó]n de .?listo|qu[eé] entiendes por|palabra .?listo'
printf '%s' "$last" | grep -qiE "$STATUS_RE" && exit 0

# ── ¿Afirma CIERRE real (algo quedó terminado/funciona/en producción)? ──
CLAIM_RE='listo para (la )?(producci|desplegar|deploy|salir|mergear)|en producci[oó]n|(ya |todo |esto |lo |la )?(qued[oó]|est[aá]|dej[eé]) *(listo|lista|terminad|completad|funcionando)|(m[oó]dulo|migraci[oó]n|feature|paridad|slice|endpoint|p[aá]gina|convergencia)[^.]{0,40}(complet|termin|listo|migrad|a la par|de punta a punta)|100% (listo|completo|a la par)|de punta a punta|ya (funciona|jala|sirve)|todo (listo|verde|jalando)'
printf '%s' "$last" | grep -qiE "$CLAIM_RE" || exit 0

# ¿El TURNO tocó CÓDIGO FUENTE? Si no, un "listo" no exige build/tests (turno de docs/config).
printf '%s' "$turn" | grep -qE '"file_path":"[^"]*\.(cs|csproj|razor|cshtml|sln|slnx)"' || exit 0

# Evidencia técnica en el turno.
printf '%s' "$turn" | grep -qiE 'dotnet (build|test)|test-unit\.sh|test-integration\.sh|scripts/(build|test)' && build=si || build=no
printf '%s' "$turn" | grep -qE '"file_path":"[^"]*\.claude/memory/' && mem=si || mem=no
# Marca de (1) confirmación de funcionalidad o (2) autorización expresa de cierre, CITADA en el mensaje.
CONF_RE='confirm[oó]|valid[oó]|luz verde (expresa|para cerrar)|autoriz[oó]|visto bueno|aprob[oó]|dio el ok|me diste (luz|el ok|autoriz)|unjordi (confirm|valid|dio|acept|aprob)|QA (visual|funcional).{0,20}(ok|pas|verde|aprob)'
printf '%s' "$last" | grep -qiE "$CONF_RE" && conf=si || conf=no

[ "$build" = si ] && [ "$mem" = si ] && [ "$conf" = si ] && exit 0

reason="DETENTE — declaraste algo LISTO/terminado/funciona tras tocar código, sin cumplir la definición mutua de LISTO.
Estado de la evidencia de ESTE turno:
  • build/tests verdes citados: ${build}
  • memoria actualizada (.claude/memory/): ${mem}
  • marca de (1) funcionalidad CONFIRMADA por unjordi o (2) autorización EXPRESA de cierre: ${conf}
Recuerda: verde técnico != LISTO. 'sigue/avanza' NO es 'listo'. Sin (1) o (2) NO puedes declarar LISTO.
Antes de cerrar:
  1) Corre build+tests y CITA la salida (0 errores/0 warnings).
  2) Si es MIGRACIÓN/aplicar-plantilla: revisa el inventario de paridad y el módulo real del legado (no tu memoria del chat).
  3) Actualiza .claude/memory/estado-proyecto.md (hecho[commit+fecha] / pendiente / fuera-por-decisión).
  4) NO declares LISTO ni abras/mergees MR a develop sin (1) confirmación funcional de unjordi o (2) su autorización expresa — y CÍTALA.
Si NO es un cierre (estás dando estatus o esperando su OK), dilo con lenguaje de estatus ('en preview', 'con tu OK', 'te aviso') y podrás cerrar el turno."

jq -n --arg r "$reason" '{decision:"block", reason:$r}'
exit 0
