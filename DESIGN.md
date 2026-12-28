# Guía de diseño de Monedo

Documento de referencia del sistema de diseño **tal como está implementado hoy** en el código (`lib/theme/app_theme.dart`, `lib/utils/*colors.dart`, `lib/widgets/*`, `lib/screens/*`). Úsalo para mantener consistencia al construir pantallas nuevas o al revisar diseño existente.

---

## 1. Filosofía

- **Material 3 como base, con identidad propia encima.** `ThemeData(useMaterial3: true)` da la estructura (NavigationBar, Card, InputDecoration…), pero los tokens de color, la tipografía y los radios son propios, no los defaults de Material.
- **Light-only.** `darkTheme` apunta al mismo `lightTheme` — no existe modo oscuro todavía. No asumas `Brightness.dark` en ningún widget nuevo.
- **Color con propósito, nunca decorativo.** Cada color de categoría/cuenta existe para que el usuario reconozca de un vistazo un ícono, chip o gráfica — por eso siempre va acompañado de ícono y/o texto, nunca es el único portador de significado (ver §3).
- **Superficies planas, profundidad con color y sombra sutil, no con `elevation`.** Casi todo usa `elevation: 0` + `boxShadow` propio o simplemente contraste de superficie (`surfaceContainerLow` vs `surfaceContainerLowest`).

---

## 2. Color

### 2.1 Tokens base (`AppTheme`)

Sistema de color inspirado en Material You (roles `primary`/`secondary`/`surfaceContainer*`), pero con paleta fija propia — **no** se genera desde un `seedColor` dinámico.

| Rol | Valor | Uso |
|---|---|---|
| `primary` | `#001F2D` (azul petróleo casi negro) | Texto de marca, AppBar del shell principal, títulos, montos de gasto |
| `primaryContainer` | `#0C3547` | Gradiente del balance card, fondos oscuros secundarios |
| `onPrimaryContainer` | `#7A9EB3` | Texto sobre `primaryContainer` |
| `onPrimaryFixedVariant` | `#264B5E` | Texto de chip "Gasto" |
| `secondary` | `#006C4B` (verde esmeralda) | **Color de acción**: botones primarios, FAB, indicador de navegación, focus de inputs, ingresos |
| `secondaryContainer` | `#96F6C8` (menta claro) | Fondos de éxito/ingreso |
| `secondaryFixed` / `secondaryFixedDim` | `#96F6C8` / `#7AD9AD` | Texto sobre fondos oscuros (balance card) |
| `background` | `#FCF9F8` (casi blanco, cálido) | Fondo de scaffold |
| `onBackground` | `#1C1B1B` | Texto principal sobre fondo |
| `surfaceContainerLowest` | `#FFFFFF` | Cards, diálogos, tiles en hover |
| `surfaceContainerLow` | `#F6F3F2` | Tiles en reposo (p. ej. `TransactionTile`) |
| `surfaceContainer` | `#F0EDEC` | Bottom nav bar |
| `surfaceContainerHigh/Highest` | `#EBE7E7` / `#E5E2E1` | Chips neutros, separadores de superficie |
| `outline` / `outlineVariant` | `#72787C` / `#C1C7CC` | Bordes de input, bordes de tile en hover |
| `onSurfaceVariant` | `#42484C` | Texto secundario, labels |
| `errorRed` | `#BA1A1A` | Errores, acción destructiva (eliminar) |
| `errorContainer` / `onErrorContainer` | `#FFDAD6` / `#93000A` | Fondo/texto de error suave |

**Regla de mapeo a `ColorScheme` de Flutter:** el theme invierte los roles Material — `ColorScheme.primary = secondary` (el verde) y `ColorScheme.secondary = primary` (el azul oscuro). Esto es intencional: los componentes Material genéricos (botones por defecto, indicadores) deben salir verdes sin tener que overridear cada uno. Si usas un widget Material "de fábrica" sin estilo explícito, su `primary` será el verde de marca.

Hay alias semánticos de compatibilidad (`income`, `expense`, `textPrimary`, `cardDark`, `accentPurple`, etc.) que apuntan a los tokens de arriba — **no crees nuevos alias**, usa siempre los tokens base (`AppTheme.secondary`, `AppTheme.primary`…) en código nuevo.

### 2.2 Color de categorías y cuentas

Sistema aparte en `lib/utils/category_colors.dart` y `lib/utils/account_colors.dart`, pensado para **distinguir series de datos** (íconos de movimiento, chips de categoría, gráficas), no para la UI de chrome.

- Cada categoría por defecto tiene un color fijo elegido a mano (Transporte = azul, Alimentación = naranja, Salud = rojo, "Otros"/"Transferencia" = gris neutro `#8B98A5` a propósito, para no competir por atención).
- Una **paleta extendida de 17 swatches**, validada para daltonismo (ver skill de dataviz interno), se reparte de forma estable por hash de nombre/id entre categorías y cuentas propias sin color elegido — así el mismo nombre siempre cae en el mismo color, sin necesidad de guardarlo.
- Orden de resolución: color elegido por el usuario → color fijo de categoría por defecto → color estable por hash.
- **Regla de accesibilidad dura: el color nunca es el único portador de significado.** Un chip de categoría siempre lleva texto; un ícono coloreado siempre va acompañado del nombre de la categoría en algún punto de la jerarquía visual.

### 2.3 Gradientes

Solo dos, usados con moderación (tarjetas "hero", nunca en superficies de lista):

```dart
// Balance card y AppBar de escritorio
LinearGradient(colors: [primary, primaryContainer], begin: topLeft, end: bottomRight)
```

El `BalanceCard` además superpone un glow radial sutil (`secondaryFixed` al 22% de opacidad, círculo de 220px, desplazado fuera del borde) para dar profundidad sin romper la superficie plana.

---

## 3. Tipografía

Dos familias de Google Fonts, con roles estrictamente separados:

| Familia | Rol | Dónde |
|---|---|---|
| **Plus Jakarta Sans** | Números, títulos, nombres propios (montos, saldo, títulos de sección, nombre de la app, título de movimiento) | `headlineLarge`, `titleLarge`, montos, AppBar title |
| **Be Vietnam Pro** | Texto de soporte: labels, notas, fechas, chips, botones de texto, contenido de diálogo | `labelStyle`, chips de tipo, notas, navegación inferior |

No mezcles las dos dentro del mismo bloque de texto (p. ej. no uses Be Vietnam Pro para un monto). El criterio es: **si es un dato o un título que el usuario debe reconocer rápido → Jakarta; si es texto de apoyo/etiqueta → Be Vietnam Pro.**

### Escala tipográfica observada

| Tamaño | Peso | Uso |
|---|---|---|
| 34px | 700, `letterSpacing: -0.68` | Monto grande (balance card) |
| 20px | 800, `letterSpacing: -0.4` | Título de marca en AppBar |
| 17–18px | 600–700 | Títulos de diálogo, títulos de sección |
| 14–15px | 600–700 | Títulos de tile, montos de lista, botones |
| 11–13px | 600–700, `letterSpacing` 0.5–1.5 en mayúsculas | Eyebrows/kickers ("BALANCE DISPONIBLE"), chips de tipo |
| 10–12px | 500–700 | Labels de navegación, fechas, metadatos |

**Patrón de "eyebrow":** textos de apoyo en mayúsculas usan `letterSpacing` positivo (1.5) para separar las letras; los títulos grandes en cambio usan `letterSpacing` **negativo** (-0.4 a -0.72) para compactar números y titulares — es el par de reglas tipográficas más repetido en la app.

---

## 4. Espaciado y geometría

### 4.1 Padding de pantalla

- **20px**: padding estándar de contenido en móvil (`SingleChildScrollView(padding: EdgeInsets.all(20))`).
- **24px**: padding interno de cards/secciones grandes y de formularios.
- **28px**: padding de hojas modales tipo bottom-sheet y del balance card (elemento "hero").
- **8–16px**: gaps entre elementos dentro de un tile/fila (14px es el gap horizontal típico ícono↔texto).

### 4.2 Radios de borde (escala, de más a menos usado)

| Radio | Uso |
|---|---|
| `100` (pill/stadium) | Botones primarios, chips, avatares circulares, badges de tipo — **cualquier elemento que deba leerse como "acción" o "etiqueta"** |
| `28` | Hoja modal / bottom sheet (esquina superior), balance card grande |
| `20` | Diálogos (`AlertDialog`), cards de sección, contenedores hero secundarios |
| `16` | Tiles de lista (`TransactionTile`), botones de icono en cards, diálogos secundarios |
| `14` | Contenedor de ícono cuadrado (categoría), inputs agrupados |
| `12` | Elementos pequeños dentro de una card |
| `8` | Chips pequeños, indicadores de progreso finos |
| `2–4` | Detalles mínimos: separadores de barra, indicadores de selección |

Regla práctica: **radio crece con la jerarquía/protagonismo del elemento.** Una pantalla o modal completo → 20–28. Un tile de lista → 16. Un ícono contenedor pequeño → 14. Una acción/etiqueta → 100 (pill).

### 4.3 Sombra

No hay una escala de elevación Material estándar; las sombras son manuales y discretas, casi siempre `primary` con opacidad baja:

```dart
BoxShadow(color: AppTheme.primary.withOpacity(0.08–0.18), blurRadius: 16–28, offset: Offset(0, 6–10))
```

Se usan solo en estados interactivos (hover de tile) o en elementos flotantes sobre el contenido (toast). Las cards en reposo son planas (`elevation: 0`, sin sombra) — el contraste viene del color de superficie, no de la sombra.

---

## 5. Componentes

### 5.1 Botones

- **Primario** (`ElevatedButton`): `StadiumBorder` (pill completo), fondo `secondary`, sin elevación, padding `32h/16v`, texto Jakarta 14px/600.
- **Texto** (`TextButton`): usado en diálogos para "Cancelar"/acciones secundarias, color `onSurfaceVariant`; la acción destructiva en texto usa `errorRed`.
- **Botón de ícono circular** (acciones inline: editar/eliminar en un tile): contenedor `padding: 6`, `borderRadius: 100`, fondo tenue del color de la acción (`surfaceContainer` para editar, `errorContainer` para eliminar), ícono 16px.

### 5.2 Inputs

`UnderlineInputBorder` (sin relleno, sin caja) — no cards de input. Borde 2px `surfaceVariant` en reposo, 2px `secondary` en foco. Label Be Vietnam Pro 14px que flota a 12px `secondary` al enfocar.

### 5.3 Cards y tiles

- **Card genérica** (`CardTheme`): radio 14, sin elevación, `surfaceTintColor: transparent` (evita el tinte automático de M3 al superponer).
- **Tile de lista** (`TransactionTile` como referencia canónica): radio 16, fondo `surfaceContainerLow` en reposo → `surfaceContainerLowest` + borde `outlineVariant` + sombra sutil al hacer hover (200ms `AnimatedContainer`). Ícono de categoría en contenedor 50×50, radio 14, fondo del color de categoría al 14% de opacidad.

### 5.4 Navegación

- `NavigationBar` (M3) fijo abajo en móvil, fondo `surfaceContainer`, indicador `secondary`, labels siempre visibles (`alwaysShow`). Íconos: variante `_outlined` sin seleccionar, `_rounded` (filled) al seleccionar — patrón consistente en las 5 pestañas (Inicio/Gastos/Stats/Metas/Ajustes).
- Escritorio (`width >= 900`) usa una pestaña adicional (Preferencias) y variantes de layout propias en varias pantallas — siempre revisa el breakpoint `isDesktop = MediaQuery width >= 900` antes de asumir layout único.

### 5.5 FAB

Solo visible en la pestaña "Inicio" (índice 0). Fondo `secondary`, ícono blanco `add_rounded`, forma circular por defecto de Flutter (no pill).

### 5.6 Diálogos

`AlertDialog` con fondo `surfaceContainerLowest`, radio 16–20 (20 es el más común para confirmaciones destructivas, 16 para las simples). Título Jakarta 600–700, contenido Be Vietnam Pro. Acciones: `TextButton` cancelar + `TextButton`/`ElevatedButton` de color `errorRed` si es destructiva.

### 5.7 Toast (`showAppToast`)

Overlay propio (no `SnackBar` de Material, salvo el `SnackBarThemeData.floating` residual). Card flotante radio 18, sombra `primary` 18%/blur 28, ícono circular 36px con fondo del color de acento al 12%. Se posiciona arriba-centrado en móvil, arriba-derecha en escritorio; entra con fade + slide (320ms `easeOutCubic`), sale en 220ms.

### 5.8 Chips de estado

Pill (`radius: 100`), padding `10h/8v` o `14h/8v`. Colores por tipo: ingreso → `secondaryContainer`/`onSecondaryContainer`; gasto → `primaryContainer` tenue/`onPrimaryFixedVariant`; transferencia → gris neutro `surfaceContainerHighest`/`onSurfaceVariant`.

---

## 6. Iconografía

- **Material Icons únicamente** (`cupertino_icons` está declarado pero el uso real es Material), en variante **rounded**.
- Patrón outline/filled: ícono `_outlined` cuando el elemento no está activo/seleccionado, `_rounded` (filled) cuando sí — se ve en la barra de navegación y en botones de acción (`edit_rounded`, `delete_rounded`, `error_outline_rounded` vs `check_circle_rounded`).
- Los íconos de categoría son elegibles por el usuario (`icon_picker.dart`) y se colorean siempre con `CategoryColors.forCategory`, nunca con un color fijo hardcodeado.

---

## 7. Interacción y motion

- **Duración estándar de micro-transición: 200ms** (`AnimatedContainer`, `AnimatedOpacity` en hover de acciones de tile).
- **Toast: 320ms de entrada / 220ms de salida**, curva `easeOutCubic` para entrada, `easeOut` para el fade.
- Hover states (desktop/web, `MouseRegion`) son la principal fuente de feedback en superficies de escritorio: cambio de fondo, aparición de borde, sombra y revelado de acciones (editar/eliminar) que en móvil están siempre visibles.
- No hay animaciones de página/ruta custom — se apoya en las transiciones por defecto de `Navigator`/`MaterialPageRoute`.

---

## 8. Layout responsive

Un solo breakpoint relevante en toda la app: **`MediaQuery.of(context).size.width >= 900` → escritorio.** Por debajo, layout móvil de una columna con `NavigationBar` inferior; por encima, aparecen variantes de rail/grid propias por pantalla y una pestaña extra (Preferencias). Al construir una pantalla nueva, decide explícitamente el comportamiento en ambos lados de ese breakpoint — no asumas que el layout móvil escala bien a escritorio sin revisión.

---

## 9. Reglas al añadir UI nueva

1. Nunca hardcodees un color hex — usa un token de `AppTheme` o, si es color de categoría/cuenta, `CategoryColors`/`AccountColors`.
2. Elige el radio por jerarquía (§4.2), no al azar: pantalla/modal completo = 20–28, tile = 16, ícono contenedor = 14, acción/etiqueta = 100.
3. Jakarta para números y títulos, Be Vietnam Pro para todo lo demás (§3).
4. Si el elemento transmite significado por color (categoría, ingreso/gasto), acompáñalo siempre de ícono y/o texto — el color solo no es una etiqueta válida.
5. `elevation: 0` por defecto; si necesitas profundidad, usa `boxShadow` con `AppTheme.primary` a baja opacidad, no el sistema de elevación de Material.
6. Revisa el comportamiento en `isDesktop` (≥900px) antes de dar por terminada una pantalla.
