# Temáticas visuales

Cada carpeta de temática contiene únicamente recursos visuales. No copies ni
edites el motor de giro para crear una variante.

Estructura recomendada:

```text
assets/themes/futbol/
  board/
    center.png
    background.png
  symbols/
    apple.png
    bell.png
    cherry.png
    lemon.png
    orange.png
    plum.png
    seven.png
    star.png
    watermelon.png
```

Los archivos de `symbols/` sustituyen los IDs del motor de juego. Los nombres
son técnicos y estables: no cambies `cherry.png` por `balon.png`; usa el
archivo `cherry.png` con la imagen de un balón. Así se conserva la lógica de
probabilidades, premios y estadísticas.

La configuración de rutas, marco y estados de las celdas vive en
`lib/theme/slot_machine_theme.dart`.
