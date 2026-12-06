# Plan formal de implementación por sprints

**Proyecto:** Tragamonedas  
**Base:** auditoría documentada en `AUDITORIA_CODIGO.md`  
**Modalidad:** implementación incremental, con validación al cierre de cada sprint  
**Estado:** ejecución local completada para Sprints 0 a 5 el 26 de agosto de
2026. Los Sprints 6 a 9 requieren decisiones y credenciales externas antes de
activarse.

## Objetivo general

Llevar la aplicación desde la versión local actualmente apta para prueba cerrada
hasta una base técnica estable, mantenible y preparada para activar de forma
controlada la nube, autenticación, anuncios y futuras funciones de monetización.

## Principios de ejecución

- Mantener el mismo `applicationId` y la misma clave de firma.
- No mezclar refactors estructurales con actualizaciones grandes de dependencias.
- Cerrar cada sprint con análisis, pruebas y una revisión funcional.
- No activar dinero real, premios canjeables ni anuncios reales sin revisar
  políticas, privacidad y Data Safety.
- Trabajar en ramas separadas y conservar siempre un AAB estable de respaldo.

## Sprint 0 — Preparación y control del release

**Objetivo:** asegurar trazabilidad, respaldo y un punto de partida reproducible.

**Entregables**

- Inventario de versión actual, paquete, firma, assets y configuración de Play.
- Copia segura del keystore y verificación de que no está versionado.
- Registro del AAB estable actualmente enviado a prueba.
- Definición del nombre final de la aplicación y textos oficiales.
- Checklist de compilación y publicación.

**Criterios de aceptación**

- El equipo puede reconstruir el release sin exponer contraseñas.
- El `versionCode` siguiente está definido.
- La documentación no contiene nombres de producto contradictorios.
- Existe un procedimiento de rollback a la versión estable.

**Dependencias:** acceso al keystore, Play Console y almacenamiento seguro.

## Sprint 1 — Integridad de operaciones de juego

**Objetivo:** evitar doble ejecución, doble cobro y estados inconsistentes.

**Entregables**

- Guard o mutex para tirada, double-up, cobro y recompensas.
- Fase de juego bloqueada antes del primer `await` de una operación.
- Liberación de bloqueos mediante `finally`.
- Protección al cerrar o desmontar la pantalla durante una operación.
- Pruebas de doble toque, reentrada y operación interrumpida.

**Criterios de aceptación**

- Dos pulsaciones rápidas producen una sola tirada.
- Un cobro repetido no duplica créditos.
- No se puede iniciar una nueva acción mientras otra está en curso.
- El estado visual siempre coincide con el saldo persistido.
- Las pruebas existentes continúan pasando.

**Riesgo:** cambios en los tiempos de animación o audio.  
**Mitigación:** conservar las duraciones actuales y probar secuencias completas.

## Sprint 2 — Modelo de estadísticas y economía

**Objetivo:** hacer que RTP, premios, eventos, rachas e historial representen
la experiencia real.

**Entregables**

- Modelo único para tirada normal, evento especial y tiro gratis.
- Relación entre tirada principal y evento derivado mediante identificador.
- Decisión documentada sobre qué entra en RTP, total de apuestas y rachas.
- Corrección del tratamiento de tiradas gratuitas.
- Pruebas de estadísticas con combinaciones normales, eventos y premios.

**Criterios de aceptación**

- Una tirada no se contabiliza dos veces accidentalmente.
- Los tiros gratis tienen una regla de contabilización explícita.
- RTP y tasa de victoria son reproducibles con datos conocidos.
- El historial coincide con las acciones observadas en el juego.

**Dependencias:** Sprint 1 y decisión de producto sobre las métricas.

## Sprint 3 — Persistencia local robusta

**Objetivo:** blindar SQLite y sus migraciones para actualizaciones futuras.

**Entregables**

- Tests de creación de base y migraciones de versiones 1, 2 y 3.
- Manejo uniforme de base vacía, fila wallet ausente y datos corruptos.
- Validación de límites y valores no negativos en créditos y premios.
- Revisión de índices y consultas del historial.
- Registro controlado de errores de persistencia.

**Criterios de aceptación**

- Una instalación nueva crea correctamente el wallet.
- Una actualización conserva créditos e historial.
- Las migraciones son idempotentes dentro de su flujo normal.
- Un fallo de estadísticas no bloquea una tirada.
- No se pierden créditos por cierre de proceso durante una operación válida.

## Sprint 4 — Arquitectura y mantenibilidad

**Objetivo:** reducir complejidad en `GameController` y aislar responsabilidades.

**Entregables**

- Separación de coordinación de juego, economía, eventos y UI.
- Modelo de resultados de tirada y eventos en lugar de mapas/strings dispersos.
- Servicio central para temporizadores, mensajes y generaciones de animación.
- Configuración de orientación ejecutada una sola vez en el arranque.
- Eliminación de duplicación evidente y normalización de nombres.

**Criterios de aceptación**

- El controlador principal tiene responsabilidades delimitadas.
- Los mensajes diferidos no sobrescriben una secuencia posterior.
- Las pruebas pueden sustituir DAOs y audio por dobles.
- No cambia el comportamiento funcional esperado.

**Dependencias:** Sprints 1, 2 y 3.

## Sprint 5 — Cobertura y pruebas de aceptación

**Objetivo:** cubrir los caminos que hoy no están representados por pruebas.

**Entregables**

- Tests unitarios de DAOs y migraciones.
- Tests del controlador para ganar, perder, evento, double-up y cashout.
- Tests de recompensas y protección de reloj.
- Tests de autenticación en modo configurado y no configurado.
- Smoke test de pantalla principal en Android.
- Cobertura separada por módulo, no solo porcentaje global.

**Criterios de aceptación**

- Todos los caminos críticos tienen al menos una prueba positiva y una negativa.
- El pipeline de validación ejecuta analyze, tests y build release.
- Ningún error de prueba queda oculto por callbacks no esperados.

## Sprint 6 — Supabase y Google OAuth

**Objetivo:** activar nube únicamente cuando el producto esté preparado.

**Entregables**

- Migraciones SQL versionadas.
- Tablas, relaciones, índices y políticas RLS documentadas.
- Inicio de sesión exclusivo con Google.
- Persistencia de perfil, wallet, historial y preferencias según el alcance final.
- Resolución de conflictos entre datos locales y remotos.
- Variables de build gestionadas como secretos.
- Pruebas de sesión expirada, logout, red ausente y reintento.

**Criterios de aceptación**

- Ninguna clave secreta aparece en Dart, Git, AAB ni logs.
- Un usuario puede iniciar sesión y recuperar su información.
- Las políticas RLS impiden leer o modificar datos de otro usuario.
- El modo offline tiene comportamiento definido.
- La política de privacidad y Data Safety reflejan la implementación real.

**Dependencias:** Sprints 3 y 5; proyecto Supabase configurado.

## Sprint 7 — Carcasa y activación de anuncios

**Objetivo:** integrar anuncios solo después de tener consentimiento y política
actualizados.

**Entregables**

- Selección documentada del proveedor.
- Inicialización controlada del SDK.
- Banner, interstitial y rewarded conectados a placements existentes.
- Manejo de carga, error, ausencia de red y límite de frecuencia.
- Recompensa otorgada únicamente tras confirmación válida del anuncio.
- Actualización de privacidad, Data Safety y ficha de Play.

**Criterios de aceptación**

- La app sigue funcionando si el anuncio no carga.
- No se otorgan recompensas por cerrar o falsificar un anuncio.
- No se muestran anuncios durante estados críticos de juego.
- Se validan las edades, consentimiento y regiones requeridas.

**Dependencias:** Sprint 6 si la identidad del usuario participa en recompensas.

## Sprint 8 — Actualización de plataforma y optimización

**Objetivo:** dejar el proyecto alineado con las versiones soportadas y reducir
riesgos de tamaño y mantenimiento.

**Entregables**

- Actualización gradual de Gradle, AGP y Kotlin.
- Actualización de dependencias Dart por grupos.
- Inventario y limpieza de audio duplicado o no usado.
- Revisión del tamaño del AAB y tiempos de arranque.
- Verificación en dispositivos de gama baja y distintas densidades.

**Criterios de aceptación**

- `flutter analyze`, tests y build release pasan tras cada grupo de cambios.
- No hay advertencias críticas de compatibilidad.
- El AAB no aumenta innecesariamente de tamaño.
- El audio y las animaciones conservan su comportamiento.

**Dependencias:** estabilidad funcional de Sprints 1–5.

## Sprint 9 — Preparación de producción

**Objetivo:** cerrar el paquete de publicación y la operación posterior al
lanzamiento.

**Entregables**

- AAB firmado con `versionCode` nuevo.
- Ficha, capturas, icono, clasificación y política revisados.
- Declaraciones de créditos virtuales sin valor monetario confirmadas.
- Pruebas en canal cerrado y revisión de feedback.
- Checklist de publicación y plan de soporte.
- Registro de versión y notas de lanzamiento.

**Criterios de aceptación**

- La ficha describe exactamente la funcionalidad disponible.
- Las capturas representan la versión enviada.
- No existen bloqueadores técnicos ni de cumplimiento conocidos.
- El equipo sabe responder a fallos, reseñas y rollback.

## Orden recomendado y dependencias

```text
Sprint 0
   ↓
Sprint 1 → Sprint 2 → Sprint 3
                         ↓
                    Sprint 4 → Sprint 5
                                   ↓
                         Sprint 6 → Sprint 7
                                   ↓
                         Sprint 8 → Sprint 9
```

Los Sprints 6 y 7 son opcionales para la versión local actual. No deben
iniciarse solo por tener las clases preparadas: requieren decisiones de producto,
política y seguridad.

## Definition of Done común

Un sprint se considera terminado cuando:

- El alcance comprometido está implementado y revisado.
- Las pruebas nuevas y existentes pasan.
- `flutter analyze` no reporta problemas.
- No quedan secretos en el código ni en los artefactos.
- La documentación afectada está actualizada.
- Existe evidencia funcional o técnica del criterio de aceptación.
- Se registra el riesgo residual y el siguiente paso.

## Indicadores de seguimiento

- Incidencias de doble acción por cada 100 sesiones.
- Errores de persistencia y migración.
- Diferencia entre historial visual y estadísticas almacenadas.
- Cobertura por módulo crítico.
- Tiempo de arranque y tamaño del AAB.
- Tasa de errores de login y sincronización, cuando se active cloud.
- Tasa de anuncios fallidos y recompensas confirmadas, cuando se active ads.

## Decisiones pendientes

1. Nombre definitivo de la aplicación.
2. Alcance real de Supabase para la primera versión cloud.
3. Proveedor de anuncios y regiones objetivo.
4. Si los eventos cuentan como parte de la tirada original o como registros
   separados.
5. Meta de cobertura para controlador, persistencia y UI.
6. Política de actualización de dependencias y frecuencia de releases.

## Registro de ejecución — 26 de agosto de 2026

### Sprints 0 y 1 — completados

- Se alineó el nombre y la descripción de producto con la ficha de Play.
- Se añadieron bloqueos de reentrada para tiradas, double-up, cobros y las dos
  recompensas. Todos se liberan en `finally` y se cancelan temporizadores al
  desmontar el controlador.
- Se añadieron pruebas de pulsación repetida para cobro y recompensa temporal.

### Sprints 2 y 3 — completados

- La decisión de métricas es **un registro por ronda resuelta**: una ronda
  normal o un evento especial, nunca ambos. Un tiro gratis queda registrado
  como evento `free_spin` con la apuesta original y su premio final.
- Se añadió `spin_kind` y migración SQLite v4 para distinguir rondas normales
  de eventos sin perder historiales existentes.
- El registro de estadísticas ya no puede impedir una ronda ya pagada.
- La billetera recupera una fila ausente en las operaciones administrativas y
  de abono, sin modificar el comportamiento de débito o recompensas ante una
  base dañada.

### Sprints 4 y 5 — completados en el alcance seguro de esta versión

- La orientación vertical se configura una vez durante el arranque, no en cada
  reconstrucción de la interfaz.
- Validación ejecutada: `flutter analyze` sin incidencias y 15 pruebas
  automatizadas aprobadas.
- Se generó y verificó un AAB firmado de release. La actualización integral de
  Gradle/AGP/Kotlin se mantiene como Sprint 8 para no mezclarla con cambios de
  estabilidad.

### Sprints 6 a 9 — pendientes de activación

Supabase, inicio de sesión Google y anuncios permanecen desactivados. Para
activarlos se requieren las migraciones, RLS, credenciales de producción,
consentimiento, política de privacidad y declaraciones de Google Play
correspondientes. No se habilitarán automáticamente en el AAB local.
