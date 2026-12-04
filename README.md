# Guía de Framebuffer, Tipos de Conector y Monitores en macOS (AMD Radeon)

Esta guía explica cómo identificar qué puerto físico (Framebuffer) de tu tarjeta gráfica AMD está usando cada monitor en macOS, qué tipo de conector tiene asignado actualmente y qué valor hexadecimal necesita para configurarlo correctamente (por ejemplo, en OpenCore / WhateverGreen).

---

## 1. Comando de diagnóstico rápido

Ejecuta este comando en la **Terminal** para listar los Framebuffers activos (`@0` a `@5`), su tipo de conector actual y el identificador del monitor conectado:

```bash
for i in {0..5}; do
  echo "=== Framebuffer @${i} ==="
  ioreg -r -n "ATY,AMD,RadeonFramebuffer@${i}" -l | grep -E "connector-type|port-number|IODisplayName|display0|name"
  echo ""
done
```

---

## 2. Tabla de referencia: Tipos de Conector

El valor que devuelve `ioreg` en `connector-type` está en formato **decimal**. Usa esta tabla para traducirlo al tipo de conexión real y a su valor **hexadecimal (Little Endian)** necesario para parches de *DeviceProperties*:

| Valor Decimal (`ioreg`) | Valor Hexadecimal (`config.plist`) | Tipo de Conector | Uso habitual |
| :--- | :--- | :--- | :--- |
| `2` | `<02 00 00 00>` | **LVDS / eDP** | Pantallas internas de portátiles |
| `4` | `<04 00 00 00>` | **DVI-D** | Digital DVI (Single/Dual Link) |
| `16` | `<10 00 00 00>` | **VGA** | Conexión analógica antigua |
| `512` | `<00 02 00 00>` | **DVI-I** | DVI con soporte analógico y digital |
| `1024` | `<00 04 00 00>` | **HDMI** | Puertos HDMI estándar (requiere este valor para audio HDMI) |
| `2048` | `<00 08 00 00>` | **DisplayPort (DP)** | Puertos DisplayPort y USB-C / Thunderbolt |

---

## 3. Ejemplo práctico de interpretación

Supongamos que al ejecutar el comando anterior obtienes la siguiente salida:

```text
=== Framebuffer @2 ===
    "connector-type" = 1024
    "AppleDisplay-220e-3545"

=== Framebuffer @3 ===
    "connector-type" = 2048
    "AppleDisplay-22f0-3320"
```

### Análisis paso a paso:

1. **Identificación del monitor:**
   * Los códigos `220e-3545` y `22f0-3320` corresponden al **Vendor ID** y **Product ID** en hexadecimal de tus pantallas (por ejemplo, *HP 24fw* y *HP 24es*). Puedes verificar qué código pertenece a cada monitor en *Información del Sistema > Gráficos/Pantallas* o mediante el comando `ioreg -lw0 | grep IODisplayPrefsKey`.
2. **Estado actual vs. Corrección necesaria:**
   * **Framebuffer `@2` (`AppleDisplay-220e-3545` / HP 24fw):** Actualmente reporta `1024` (HDMI). Si este monitor está conectado físicamente por DisplayPort, debes forzar el conector a **`<00 08 00 00>`** (`2048`).
   * **Framebuffer `@3` (`AppleDisplay-22f0-3320` / HP 24es):** Actualmente reporta `2048` (DisplayPort). Si este monitor está conectado físicamente por HDMI (o necesitas habilitar el audio por HDMI), debes forzar el conector a **`<00 04 00 00>`** (`1024`).

> **Nota sobre la numeración de índices:** En `ioreg` los Framebuffers suelen empezar en `@0`, mientras que en algunas herramientas o parches de *WhateverGreen* (`framebuffer-conX-type`) el índice `con0` equivale a `@0`, `con1` a `@1`, `con2` a `@2`, etc. Verifica siempre el `port-number` asociado antes de aplicar el parche.

---

## 4. Script visual en Terminal (Alternativa rápida)

Para evitar cruzar datos manualmente sin depender de la interfaz de Hackintool, puedes guardar y ejecutar este script en Bash para ver una tabla limpia en tu Terminal:

```bash
#!/bin/bash
printf "%-15s %-12s %-18s %-25s\n" "FRAMEBUFFER" "PORT-NUM" "CONECTOR ACTUAL" "MONITOR DETECTADO"
printf "%-15s %-12s %-18s %-25s\n" "-----------" "--------" "---------------" "-----------------"

for i in {0..5}; do
  DATA=\((ioreg -r -n "ATY,AMD,RadeonFramebuffer@\){i}" -l)
  if [ -n "\$DATA" ]; then
    CONN=(echo "DATA" | grep '"connector-type"' | awk -F'= ' '{print \$2}' | tr -d ' ')
    PORT=(echo "DATA" | grep '"port-number"' | awk -F'= ' '{print \$2}' | tr -d ' ')
    DISP=(echo "DATA" | grep -o 'AppleDisplay-[a-zA-Z0-9-]*' | head -n 1)

    case "\$CONN" in
      2) TYPE="LVDS (<02000000>)" ;;
      4) TYPE="DVI (<04000000>)" ;;
      1024) TYPE="HDMI (<00040000>)" ;;
      2048) TYPE="DP (<00080000>)" ;;
      *) TYPE="Otro (\$CONN)" ;;
    esac

    [ -z "\$DISP" ] && DISP="Sin monitor"
    printf "%-15s %-12s %-18s %-25s\n" "@i" "{PORT:-N/A}" "TYPE" "DISP"
  fi
done
```

