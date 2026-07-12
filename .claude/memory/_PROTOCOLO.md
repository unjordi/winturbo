---
name: protocolo-de-memoria
description: Cómo iniciar, seguir y actualizar el sistema de memoria/seguimiento sin perder el hilo
type: reference
---

# Protocolo de memoria y seguimiento

Este sistema existe por una lección real: **cuando el contexto se llena, se pierde el hilo y se
olvida actualizar el estado**. Estas reglas lo evitan. La memoria es el *resumen navegable y durable*;
`AGENTS.md` es la *ley de arquitectura*; el *detalle vivo* va en notas de feature.

## Cómo INICIAR una sesión
1. Lee `MEMORY.md` (índice) → de ahí salta a las notas relevantes.
2. Lee `estado-proyecto.md` para saber dónde quedó el avance (ancla a commit+fecha).
3. Si vas a tocar arquitectura, lee la sección pertinente de `AGENTS.md`.
4. Confirma el entorno con `entorno-maquina.md` (sobre todo en una máquina nueva).

## Cómo SEGUIR durante el trabajo
- Trabaja por slices/ideas cerradas; respeta el orden de capas (Domain → … → Tests).
- Usa las skills de `.claude/skills/` para no re-decidir lo ya decidido.
- Commitea conforme cierras cada idea (Conventional Commits en español).

## Cómo ACTUALIZAR la memoria (no opcional)
Actualiza **al cerrar cada slice/feature o antes de quedarte sin contexto**:
- En `estado-proyecto.md`: mueve ítems de **Pendiente** → **Hecho** (con el commit + fecha del merge);
  registra **Decisiones**; si algo se deja fuera a propósito, ponlo en **FUERA por decisión** (NO en pendiente).
- Ajusta el resumen de una línea de la nota en `MEMORY.md` para que refleje el nuevo estado.
- Crea una nota de feature nueva cuando un área crezca; enlázala desde `MEMORY.md` y con wikilinks `[[...]]`.

## Convenciones de las notas
- **Frontmatter** mínimo: `name`, `description`, `type` (`project` = estado/infra; `feedback` = preferencias/reglas
  del usuario; `reference` = mañas técnicas).
- Cuerpo en **bullets densos**; **negritas** para términos clave; código inline con backticks para identificadores reales.
- Patrón accionable: secciones **`**Why:**`** (por qué existe) y **`**How to apply:**`** (qué hacer la próxima vez).
- Enlaza notas relacionadas con wikilinks `[[nombre-nota]]`.
- Registra gotchas con énfasis (`**NO usar X**`) para no repetir errores.

## Distinción crítica
**Pendiente** (falta hacer) ≠ **Fuera por decisión** (no se hará a propósito; NO es una regresión ni un bug a "arreglar").
Mantener esta separación evita que una sesión futura reintroduzca trabajo descartado.

## Enforcement por hooks (esto ya NO es solo aspiracional)
Antes, este protocolo dependía de que el agente se acordara de seguirlo — y justo cuando el contexto
se llenaba, dejaba de acordarse. Ahora tres hooks del repo (`.claude/settings.json`, viajan por git,
aplican en toda máquina) lo hacen cumplir:
- **SessionStart (`sesion-inicio.sh`)** — al iniciar/retomar/compactar reinyecta rama + norma de git +
  la orden de leer `MEMORY.md`/`estado-proyecto.md`/`AGENTS.md`. Cubre el paso "Cómo INICIAR" de arriba.
- **PreCompact (`precompact-volcar-estado.sh`)** — antes de que el contexto se compacte (el momento en que
  se perdía el hilo), obliga a volcar avance/decisiones/pendientes a `estado-proyecto.md`.
- **Stop (`dod-verificar.sh`)** — bloquea el cierre del turno si declaras algo "listo/en producción"
  tras tocar código fuente sin evidencia de build+tests verdes y memoria actualizada. Es la "definición
  de terminado" con evidencia: nada se da por hecho sin verificarlo contra el código, AGENTS.md y (en
  migración) el inventario de paridad y la app legada.

Los hooks recuerdan y bloquean, pero **el contenido de la memoria lo sigues escribiendo tú**: el hook
te frena, no piensa por ti.

## Trabajo en paralelo (varios devs) sin romper el cerebro
El cerebro viaja por git, así que varios devs en ramas distintas pueden **chocar al editar los mismos
archivos de memoria**. Para que el trabajo en paralelo no genere conflictos de merge:
- **Una nota por feature, no todos sobre un archivo.** Cada slice/módulo grande vive en su propia nota
  `.claude/memory/<feature>.md` (enlázala desde `MEMORY.md`). Dos devs en features distintas no tocan
  el mismo archivo → cero conflictos.
- **Bitácora append-only con `merge=union`.** Al cerrar un slice, registra **una línea al final** de
  [`bitacora.md`](bitacora.md) (`- fecha · rama · quién · qué`). Nunca edites líneas viejas.
  `.gitattributes` marca ese archivo (y el `docs/inventario-paridad.md` de migraciones) con
  `merge=union`: git fusiona los apéndices de **todos** los devs sin conflicto. Es el log cronológico
  conflict-free del equipo.
- **`estado-proyecto.md` = snapshot curado**, se consolida al **cerrar/mergear** (no en caliente por
  varios a la vez). El detalle en vuelo va en la nota de feature.
- **Estado volátil por-dev/máquina → `*.local.md`** (gitignored, no se indexa en `MEMORY.md`): notas
  personales, rutas locales, secretos. No viajan por git ni generan conflicto. (Cuidado: en `.gitignore`
  el patrón `*.local.md` va en su PROPIA línea; un `#` de comentario en la misma línea lo rompe.)
- **`AGENTS.md`, `_PROTOCOLO.md`, `decisiones-infra.md`** cambian rara vez (contrato/normas) → poco
  riesgo; un cambio estructural ahí se coordina con el equipo.
