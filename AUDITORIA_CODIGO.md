# Informe de auditoría — Tragamonedas

**Fecha:** 26 de agosto de 2026  
**Proyecto auditado:** `C:\Codigos\Tragamonedas`  
**Alcance:** documentación, Flutter/Dart, persistencia local, flujo de juego, audio, autenticación, carcasa de anuncios, Android/release, pruebas y dependencias.

## Resumen ejecutivo

El proyecto está en condiciones de compilar y tiene una base razonable para la
prueba cerrada: `flutter analyze` no reporta problemas y las 13 pruebas
automatizadas existentes pasan. La separación entre estado, motor de tiradas,
DAO de SQLite y widgets es una buena base para continuar.

No obstante, la auditoría encuentra cuatro riesgos importantes antes de
considerarlo técnicamente maduro:

1. Las acciones asíncronas de tirada y cobro no tienen un bloqueo de operación
   explícito. Una doble pulsación rápida podría iniciar dos flujos o cobrar dos
   veces antes de que el estado visual se actualice.
2. El modelo de estadísticas mezcla tiradas normales y eventos especiales. Las
   tiradas gratis se excluyen por `total_bet > 0` y algunos eventos pueden
   contabilizarse como una tirada adicional, alterando RTP, contador y rachas.
3. La integración cloud está preparada, pero no está conectada por defecto en
   el AAB: Supabase solo se inicializa si se proporcionan variables
   `--dart-define`. Además, no hay migraciones, esquema ni funciones Supabase
   dentro del repositorio para reproducir el backend.
4. `android/key.properties` existe localmente con contraseñas en texto plano.
   Está correctamente ignorado por Git, pero debe protegerse y rotarse si se
   hubiera compartido, respaldado públicamente o incluido en algún registro.

Conclusión: **apto para continuar la prueba cerrada con la funcionalidad local
actual**, pero **no conviene activar todavía sincronización cloud, premios
reales o anuncios reales** sin cerrar los puntos anteriores.

## Documentación encontrada

- `README.md`: documento principal del trabajo. Describe SQLite local,
  Supabase pendiente, carcasa de anuncios, política de privacidad y proceso de
  release.
- `.claude/worktrees/quirky-wright-1bf40a/README.md`: README aislado de un
  worktree; no debe considerarse la documentación principal del proyecto.
- `privacy-site/index.html`: política publicada localmente para el sitio de
  privacidad.

El README principal está parcialmente desactualizado respecto al estado actual:
su nombre de ficha dice `Tragamonedas - Super Alianza`, mientras que durante el
trabajo también se ha usado `Tragamonedas - Super Classic`. El nombre del
manifest es `Tragamonedas` y el título de `MaterialApp` usa `Tragamonedas —
Super Alianza`. Conviene elegir un nombre definitivo y usarlo de forma
consistente.

## Comprobaciones ejecutadas

| Comprobación | Resultado |
|---|---|
| `flutter analyze` | Correcto: sin issues |
| `flutter test` | Correcto: 13 pruebas pasan |
| `flutter test --coverage` | Correcto; 164/210 líneas cubiertas (78.1%), pero concentradas en `spin_engine.dart` y `symbols.dart` |
| `flutter pub outdated` | 24 dependencias bloqueadas a versiones antiguas; hay actualizaciones menores y algunas mayores |
| Validación de formato | El formateador detectó archivos Dart que no estaban formateados según la configuración actual |
| `git diff --check` | Detecta una línea en blanco al final de `lib/ui/widgets/center_display.dart` |
| Build AAB release | Compilación previa correcta con firma release y recursos de icono incluidos |

El repositorio tiene muchos cambios locales y archivos no versionados. No se
realizó limpieza, reset ni eliminación de cambios para no afectar trabajo en
curso.

## Hallazgos prioritarios

### P0 — Proteger la clave de firma local

**Ubicación:** `android/key.properties` y `android/app/build.gradle.kts:39-48`.

El archivo de propiedades contiene las contraseñas reales en texto plano. El
archivo y el keystore están excluidos por `.gitignore`, lo cual evita el riesgo
de commit accidental, pero no protege el equipo, copias de seguridad, malware,
logs o sincronización de carpetas.

**Acción recomendada:** conservar el keystore en almacenamiento seguro, no
mostrar nunca sus valores, comprobar que nunca estuvo en un commit o servicio
externo y rotar la clave si existió exposición. Para CI, usar secretos del
proveedor y crear `key.properties` durante el job.

### P1 — Bloqueo contra doble tirada y doble cobro

**Ubicación:** `lib/state/game_controller.dart:163-183`, `185-246` y
`681-700`.

`playOrDouble()` consulta `state.isBusy`, pero `_spin()` realiza varios `await`
antes de marcar el estado como `spinning`. Dos toques sucesivos pueden entrar
antes de ese cambio. `cashout()` también lee `state.winnings`, espera a
`addCredits()` y solo después limpia las ganancias. El DAO protege algunas
operaciones mediante transacciones SQLite, pero la intención de cobro no queda
bloqueada a nivel de controlador.

**Acción recomendada:** añadir un guard de operación (`_spinInProgress`,
`_cashoutInProgress` o un mutex), marcar la fase antes del primer `await`, y
liberar el guard en `finally`. Añadir pruebas de doble tap y de dispose durante
una operación.

### P1 — Estadísticas y eventos especiales no tienen un modelo único

**Ubicación:** `lib/data/db/stats_dao.dart:86-160` y
`lib/state/game_controller.dart:267-299`, `418-425`, `439-447`, `492-499`.

`StatsDao.read()` filtra por `total_bet > 0`. Por ello las tiradas gratis no
aparecen en el total. Los eventos snake y three-prizes se registran además de
la tirada que los originó, usando el importe de apuesta actual; eso puede
inflar el total apostado y cambiar RTP/racha. La semántica de `was_event` no es
uniforme para todos los casos.

**Acción recomendada:** definir un modelo explícito de registro, por ejemplo
`normal_spin`, `special_event` y `free_spin`, con `parentSpinId`, apuesta
efectiva y premio total. Decidir si los eventos son parte de la tirada original
o registros separados, y cubrir ambas decisiones con pruebas de estadísticas.

### P1 — Supabase no está conectado en el build por defecto

**Ubicación:** `lib/main.dart:9-18`, `lib/config/app_config.dart:4-11`,
`lib/auth/auth_gate.dart:24-63`.

La app solo inicializa Supabase cuando existen `SUPABASE_URL` y
`SUPABASE_PUBLISHABLE_KEY`. Sin esos defines entra en modo local y no inicia
sesión. El AAB generado para la versión local no recibe esas variables por el
comando estándar de build. Además, no se encontraron migraciones SQL, políticas
RLS versionadas ni funciones Edge en el repositorio.

**Acción recomendada:** mantener el modo local si es la decisión de producción
actual y reflejarlo claramente en la ficha/política. Si se activa cloud,
versionar migraciones y políticas RLS, configurar el build de release mediante
secretos y probar login, logout, expiración de sesión y sincronización.

### P1 — Cobertura insuficiente para una actualización de producción

Las 13 pruebas cubren principalmente `SpinEngine`. No hay cobertura equivalente
para `GameController`, SQLite/migraciones, cobro, recompensas, autenticación,
audio, widgets críticos ni Android. El 78.1% no representa la cobertura de la
aplicación completa; representa los archivos cargados por la suite actual.

**Acción recomendada:** separar tests unitarios del motor, tests de DAOs con
base temporal, tests de controlador con dobles de `CreditsDao`/`StatsDao`, y al
menos un smoke test de la pantalla principal.

## Hallazgos de prioridad media y baja

### Herramientas Android próximas a quedar fuera de soporte

La compilación funciona, pero Flutter advierte que el proyecto usa Gradle
8.12.0, Android Gradle Plugin 8.9.1 y Kotlin 2.1.0, versiones que pronto
quedarán fuera del rango soportado por Flutter instalado. La actualización debe
hacerse en una rama separada y validarse con `flutter analyze`, tests y build.

### Configuración de orientación dentro de `build`

`lib/app.dart:13` llama a `SystemChrome.setPreferredOrientations()` dentro de
`build()`. Esto puede repetir llamadas al sistema cada vez que el widget se
reconstruye. Es preferible configurarlo una vez en `main()` antes de
`runApp()`.

### Temporizadores y callbacks dispersos

`GameController` usa varios `Future.delayed`, `Timer` y callbacks de frames para
animaciones y mensajes. Algunos callbacks comprueban `mounted`, pero el diseño
no tiene un cancelador central para todos los retrasos. Un mensaje antiguo
podría ocultar o sobrescribir un mensaje nuevo después de una secuencia rápida.

**Refactor sugerido:** concentrar los temporizadores en una clase de ciclo de
partida o usar un token de generación para todos los mensajes diferidos, no
solo para el timeline visual.

### Dependencias pendientes de mantenimiento

Hay actualizaciones disponibles para `audioplayers`, `path_provider`, `sqflite`,
`sqflite_common_ffi` y otras dependencias. `flutter_riverpod` y `google_fonts`
tienen versiones mayores disponibles. No se recomienda actualizar todo junto
antes de cerrar la prueba actual; conviene actualizar por grupos y ejecutar la
matriz de pruebas después de cada grupo.

### Recursos de audio con probable duplicación

El proyecto incluye 57 recursos bajo `assets`: 16 PNG y 41 WAV. Existen varias
familias con sufijos `reference`, `v2` y `final`. Puede haber material de
análisis o versiones antiguas incluido en el paquete final.

**Acción recomendada:** elaborar un inventario de assets realmente referidos
por `sound_service.dart`, retirar duplicados solo después de confirmar que no
se usan en otras plataformas y medir el tamaño final del AAB.

### Carcasa de anuncios correctamente aislada, pero no integrada

`lib/ads/ad_service.dart` define `AdService` y `NoOpAdService`; `AdSlot` solo
reserva espacio visual. Esto es correcto para la versión actual y evita añadir
SDK, permisos y recopilación publicitaria sin decisión explícita. Antes de
activar anuncios reales habrá que actualizar política de privacidad, Data
Safety, consentimiento y pruebas de recompensa.

## Aspectos positivos

- El motor de tiradas tiene pruebas específicas para las 24 posiciones,
  desaceleración, eventos y double-up.
- El débito normal usa una transacción SQLite antes de la animación, reduciendo
  el riesgo de mostrar una tirada sin descontar créditos.
- La base de datos tiene migraciones explícitas hasta la versión 3.
- La autenticación está limitada a Google en el código preparado y no se
  encontró una clave `service_role` en Dart.
- El secreto de firma no está trackeado por Git y existe un archivo de ejemplo.
- La carcasa de anuncios está desacoplada del proveedor real.
- El AAB release y los iconos Android ya se han generado con el mismo paquete y
  la clave de carga existente.

## Plan de refactor recomendado

### Fase 1 — Seguridad y consistencia funcional

1. Confirmar protección/rotación del keystore.
2. Añadir mutex o guards para spin, double-up, recompensas y cashout.
3. Hacer `recordSpin()` explícitamente esperado o enviar errores a un canal de
   diagnóstico controlado.
4. Definir y probar la contabilidad exacta de eventos y tiradas gratis.

### Fase 2 — Pruebas y mantenibilidad

1. Añadir tests de DAOs y migraciones.
2. Añadir tests de concurrencia del controlador.
3. Extraer un modelo de resultado de tirada y una política de estadísticas.
4. Centralizar temporizadores y mensajes diferidos.
5. Mover la configuración de orientación fuera de `build()`.

### Fase 3 — Cloud y release sostenible

1. Versionar migraciones/RLS de Supabase.
2. Crear un flujo de build reproducible con defines/secretos.
3. Probar login Google y sincronización con pérdida de red y sesión expirada.
4. Actualizar dependencias y herramientas Android por etapas.
5. Auditar assets y documentar un checklist de release.

## Dictamen final

Para la versión local con fichas sin valor monetario, la app puede continuar en
prueba cerrada porque compila, analiza correctamente y sus pruebas existentes
pasan. Antes de ampliar funcionalidades o confiar en estadísticas para balancear
la economía, deben resolverse como mínimo el bloqueo de operaciones, el modelo
de registros y la cobertura de DAOs/controlador. Supabase, anuncios reales y
premios canjeables deben tratarse como un lanzamiento técnico y de cumplimiento
separado.
