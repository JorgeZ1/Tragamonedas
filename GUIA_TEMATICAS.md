# Guía de temáticas visuales

## Principio

Una temática cambia la presentación, no el motor. Las apuestas, giro, eventos,
premios, RTP, historial y base de datos continúan usando los mismos IDs de
símbolo. Esto permite publicar una máquina de fútbol, países o temporada sin
duplicar código de juego.

## Partes reemplazables

| Parte | Se configura en | Ejemplos |
|---|---|---|
| Marco del tablero | `BoardArtwork` | color, borde, radio, sombra |
| Imagen central | `BoardArtwork.centerImageAsset` | logo, trofeo, mapa |
| Estados de celda | `SlotCellArtwork` | normal, giro, ganador, evento |
| Figuras | `symbolAssets` | frutas, balones, banderas |
| Nombre del tema | `SlotMachineTheme` | México clásico, Fútbol |

## Crear una temática

1. Crea `assets/themes/<id>/board/` y `assets/themes/<id>/symbols/`.
2. Exporta imágenes PNG con fondo transparente para las figuras y una imagen
   de panel central que soporte recorte vertical/horizontal.
3. Conserva estos IDs de figuras: `apple`, `bell`, `cherry`, `lemon`,
   `orange`, `plum`, `seven`, `star` y `watermelon`.
4. En `lib/theme/slot_machine_theme.dart`, duplica `kClassicMexicoTheme` y
   sustituye colores y rutas. No modifiques `SpinEngine` ni `GameController`.
5. Cambia `kActiveSlotMachineTheme` por la nueva definición.
6. Ejecuta `flutter analyze`, `flutter test` y prueba visualmente: giro,
   premio, evento ONCE MORE, double-up y cuadrícula de apuestas.

## Ejemplo de equivalencias para fútbol

| ID técnico | Figura visual posible |
|---|---|
| `cherry` | balón |
| `apple` | portería |
| `orange` | silbato |
| `lemon` | tarjeta amarilla |
| `plum` | guante |
| `watermelon` | camiseta |
| `star` | estrella del partido |
| `seven` | dorsal 7 |
| `bell` | copa |

Los IDs `bar`, `bar1000` y `once_more` se dibujan como elementos de interfaz
del tablero, por lo que una temática puede cambiar sus colores en una segunda
iteración sin afectar la economía. Mantén `once_more` claramente distinguible:
es el disparador de eventos especiales.

## Cuándo crear una temática de juego

Solo crea una temática de juego (distintos premios, probabilidades o eventos)
cuando haya una decisión de diseño y pruebas nuevas de economía. Para una nueva
apariencia, utiliza siempre una temática visual.
