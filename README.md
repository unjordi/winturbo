# winturbo

![Última release](https://img.shields.io/github/v/release/unjordi/winturbo?label=%C3%BAltima%20release&color=2563eb)
![Descargas](https://img.shields.io/github/downloads/unjordi/winturbo/total?label=descargas&color=22c55e)
![Windows 11](https://img.shields.io/badge/Windows%2011-0078D6?logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?logo=powershell&logoColor=white)

Optimizador, *debloat* y endurecimiento de privacidad para **Windows 11**: menú interactivo por casillas (**aplicar · deshacer · no tocar**) que muestra qué ya está aplicado y qué está a medias, reporte por corrida y un modo diagnóstico de **solo lectura**. Pensado para correrse en cada instalación nueva de Windows.

> **Filosofía: limpia, no rompe.** Todo lo reversible, con respaldo, y guardias que evitan dejarte fuera de tu sesión.

## Qué hace

Cada casilla se elige por separado, en el menú o por parámetros. A grandes rasgos:

- **Privacidad y telemetría** — corta el rastreo (DiagTrack, CEIP, autologgers ETW, ~20 tareas), permisos de apps, geolocalización, Copilot/Recall.
- **Cámara y micrófono** — control de acceso de apps (reversible; no bloquea apps de videollamada por sorpresa).
- **Bloatware** — desinstala apps de relleno preinstaladas. **Conserva** Fotos, Calculadora, Teams, Outlook, Paint, Bloc de notas y Recortes.
- **Apps de empresa (opt-in)** — desinstala Teams, Outlook (nuevo) y Skype Empresarial **solo si lo eliges** (apagado por default).
- **Servicios, búsqueda indexada, componentes opcionales (DISM)** — apaga lo innecesario.
- **Tareas programadas** — elimina tareas de bloatware; opcionalmente instala un **guardián** que te avisa si Windows las recrea y te deja elegir cuáles volver a quitar.
- **UI / Modo oscuro / OneDrive** — limpia el Explorer y la barra de tareas, tema oscuro, deja OneDrive inactivo.

## Uso sin descarga manual

Siempre la última versión, sin guardar nada — PowerShell **como administrador**:

```powershell
irm https://github.com/unjordi/winturbo/releases/latest/download/winturbo.ps1 | iex
```

No requiere tocar la política de ejecución.

## Uso en PowerShell offline (con auto-actualización si hay red)

Baja `winturbo.ps1` de la [última release](https://github.com/unjordi/winturbo/releases/latest) para tenerlo en disco.

Córrelo como administrador, en Windows PowerShell 5.1 o PowerShell 7:

```powershell
powershell -ExecutionPolicy Bypass -File .\winturbo.ps1
```

Funciona sin conexión; **si hay red**, al arrancar revisa si hay una versión más nueva y **te ofrece actualizarse** solo (la baja y se relanza).

## El menú

| Marca | Significa |
|:--|:--|
| `[x]` | ya está aplicado |
| `[~]` | está a medias; el panel dice cuánto |
| `[A]` · `[D]` · `[N]` | lo que elegiste: aplicar, deshacer, no tocar |

Lo que no marcas no se toca, aunque ya esté aplicado.

## Por parámetros

```powershell
.\winturbo.ps1 -Lista                                              # nombres de las casillas
.\winturbo.ps1 -Aplicar "RegUI,Telemetria,AppX" -Desaplicar "OneDrive"
.\winturbo.ps1 -Preset Hardware -NoTocar "DISM"                    # preajuste, menos una casilla
.\winturbo.ps1 -Preset VM                                          # preajuste para máquina virtual
.\winturbo.ps1 -Mode Report                                        # SOLO LECTURA: cómo está todo
.\winturbo.ps1 -Mode Report -Aplicar "AppX,OneDrive"               # SOLO LECTURA: esas casillas
.\winturbo.ps1 -Mode Apply                                         # todo, menos el guardián
.\winturbo.ps1 -Mode Undo                                          # revierte todo
.\winturbo.ps1 -Aplicar "ModoOscuro" -Usuario ana                  # ajustes personales de otra cuenta
```

Sin guardar el archivo:

```powershell
& ([scriptblock]::Create((irm https://github.com/unjordi/winturbo/releases/latest/download/winturbo.ps1))) -Aplicar "ModoOscuro"
```

Con cualquiera de estos parámetros corre **desatendido**: no pregunta, no abre ventanas y no reinicia (avisa si hace falta). Un nombre mal escrito detiene todo antes de cambiar algo. Código de salida: `0` bien, `1` parámetros inválidos, `2` hubo errores (detalle en el reporte).

Otras opciones: `-NoUpdate` omite el chequeo de actualización y `-NoBackup` el respaldo del registro.

## Reversible

Casi todo se puede **deshacer**: marca la columna **Deshacer** en el menú, o usa `-Desaplicar` o `-Mode Undo`. Las apps desinstaladas y las tareas de telemetría no se restauran solas. Además, antes de aplicar respalda en un `.reg` las claves de registro que toca.

## Seguridad — "limpia, no rompe"

- **`-Mode Report`** no modifica nada: solo reporta el estado actual de cada parámetro que el script puede mover (a un archivo propio con timestamp).
- **Nunca te deja fuera de tu sesión.** La sección de biometría solo se aplica si detecta una **contraseña** de respaldo; si la cuenta solo tiene PIN, **no toca nada** (Windows Hello es monolítico y desactivarlo se llevaría el PIN).
- **Guardián de tareas opt-in.** No se instala sin preguntar; corre con **tus permisos** (no como SYSTEM) y con el código incrustado en la tarea (sin dejar archivos sueltos).
- **Confirmación deliberada.** Desde el menú siempre sale un diálogo antes de aplicar.
- **Respaldo.** Antes de aplicar, exporta a `.reg` las claves que modifica. Cada corrida deja un reporte en `%USERPROFILE%`.
