# Auditoría de eventos y ONCE MORE

**Fecha:** 26 de agosto de 2026  
**Alcance:** flujo ONCE MORE, Culebrita, Ruleta Loca y Tiro Gratis.  
**Método:** revisión estática de `GameController`, `SpinEngine`, UI y pruebas.

## Resumen ejecutivo

El motor sí puede disparar ONCE MORE y seleccionar uno de tres eventos, pero
la experiencia no comunica claramente qué sucede al jugador y no cuenta con
pruebas deterministas de los flujos completos. El mayor problema visible es
que los mensajes de evento están desactivados en la interfaz.

## Flujo actual

```text
Tirada pagada
  → aterriza en ONCE MORE
  → pausa de 2.1 s
  → elige al azar Culebrita / Ruleta Loca / Tiro Gratis
  → resuelve el evento
  → registra un único resultado especial y vuelve a estado idle
```

La tirada que activa ONCE MORE ya descuenta la apuesta. El evento usa esas
apuestas seleccionadas y no descuenta créditos otra vez.

## Hallazgos

### P0 — Los mensajes de eventos no aparecen

`CenterDisplay` tiene comentada la capa de mensajes. Por ello se asignan
correctamente textos como `¡EVENTO ESPECIAL!`, `¡CULEBRITA!`, `¡RULETA LOCA!`
y `¡TIRO GRATIS!`, pero no se dibujan sobre el panel central.

**Impacto:** para el jugador los cambios parecen luces y pausas sin contexto;
es la causa más probable de que los eventos parezcan no funcionar.

**Corrección propuesta:** restaurar una capa de mensaje de evento independiente
del overlay de double-up, con título, descripción, icono y botón de omitir solo
si se aprueba como decisión de producto.

### P1 — Ruleta Loca puede terminar sin premio con un mensaje engañoso

`pickThreePrizeTargets` siempre devuelve tres símbolos con premio del tablero,
aunque el jugador no haya apostado por ellos. La condición `targets.isEmpty`
no sucede con el tablero actual; por tanto `SIN PREMIOS APOSTADOS` es
inalcanzable. Si las tres figuras elegidas no tienen apuesta, el resultado es
`RULETA TERMINADA +0`, sin el sonido de pérdida previsto.

**Corrección propuesta:** decidir una regla explícita:

- seleccionar únicamente entre figuras apostadas, garantizando tres intentos
  visuales aunque se puedan repetir; o
- mantener selección aleatoria, pero mostrar claramente `SIN PREMIO ESTA VEZ`
  y reproducir la señal de pérdida cuando el total es cero.

### P1 — No hay pruebas completas y deterministas para ONCE MORE

El evento se escoge mediante aleatoriedad y los métodos de resolución del
controlador son privados. Las pruebas actuales cubren el motor de giro, pero
no fuerzan ni verifican el flujo ONCE MORE → cada evento → retorno a idle.

**Impacto:** una regresión de fase, premio, saldo, mensaje o persistencia puede
llegar a producción sin detectarse.

**Corrección propuesta:** inyectar un selector de eventos y un reloj/animador
de prueba. Crear casos para Culebrita ganadora/perdedora, Ruleta con/sin premio,
Tiro Gratis ganador/perdedor y ONCE MORE sin reentrada.

### P1 — Las pausas de eventos no se cancelan de forma uniforme

Tras varias esperas (`Future.delayed`) los eventos escriben estado sin comprobar
si el controlador sigue montado. Si se cierra la app durante la introducción o
resolución de un evento, puede quedar una operación intentando continuar sobre
un controlador ya destruido.

**Corrección propuesta:** usar una generación/cancelación única para toda la
secuencia de evento, comprobar `mounted` después de cada espera y limpiar
siempre `phase`, luces activas y celdas desactivadas en `finally`.

### P2 — Duración de Ruleta Loca excesiva

La Ruleta realiza tres giros de referencia completos de 5.72 s, más pausas y
presentación. Un evento puede superar los 20 s antes de volver al juego.

**Corrección propuesta:** usar la línea de tiempo corta ya disponible para
eventos o reducir los dos últimos recorridos, conservando solo una frenada
larga para el último premio.

### P2 — El balance teórico del evento requiere simulación

La probabilidad de ONCE MORE se calcula junto con un promedio de exposición de
los tres eventos, pero Culebrita, Ruleta y Tiro Gratis tienen distribuciones
distintas. La selección final es uniforme y no existe una simulación que
contraste RTP objetivo, frecuencia de eventos y premio medio real.

**Corrección propuesta:** simulación reproducible de al menos 100 000 rondas
por patrones de apuesta, separando normal, evento y tiro gratis.

## Aspectos correctos actuales

- ONCE MORE no se puede activar durante un tiro gratis, evitando eventos
  recursivos.
- Culebrita evita terminar sobre ONCE MORE.
- El evento no descuenta una segunda apuesta.
- El resultado especial se registra una sola vez en las estadísticas.
- Las luces/celdas del evento no cambian premios ni símbolos del tablero.

## Orden recomendado de corrección

1. Restaurar y diseñar el mensaje visual de eventos.
2. Definir el resultado cero de Ruleta Loca y corregir su feedback.
3. Blindar cancelación y retorno a idle con `finally`.
4. Hacer la selección inyectable y añadir pruebas de flujo completo.
5. Medir duración y simular RTP antes de modificar probabilidades.

## Criterios de aceptación

- El jugador identifica inmediatamente qué evento se activó y qué ganó.
- Cada evento termina siempre en `idle`, sin luces o celdas bloqueadas.
- Un resultado de cero comunica pérdida, no premio.
- No hay cobro duplicado ni apuesta adicional.
- Las pruebas fuerzan los tres eventos y validan saldo, mensaje, fase e
  historial.
