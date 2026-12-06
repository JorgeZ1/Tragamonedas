# Plan de implementación: eventos y ONCE MORE

## Alcance de este split

Este trabajo refuerza la lógica de los eventos especiales y de `ONCE MORE`: sus transiciones, resultados, tiempos y pruebas. No cambia su presentación visual.

Los avisos o mensajes de eventos en el centro quedan **fuera de este split**. Se implementarán en un split posterior, diseñados para no competir con los dos LED de `DOBLAR` de la calavera.

## Sprint E1 — Contrato de eventos y ciclo de vida

- Definir tipos y resultados explícitos para cada evento: Serpiente, Ruleta Loca y Tirada Gratis.
- Convertir el flujo en estados verificables: selección, recorrido, resolución, cobro y limpieza.
- Proteger esperas asíncronas con cancelación o un identificador de ejecución; nunca dejar una animación o estado activo al abandonar la pantalla.
- Mantener la regla económica: una sola apuesta por giro; `ONCE MORE` no cobra otra apuesta.

**Validación:** ningún botón queda bloqueado tras un evento, no hay doble cobro y cada evento termina siempre en un estado limpio.

## Sprint E2 — Reglas de resultado y ritmo

- Corregir Ruleta Loca para evitar un evento mostrado como premio que termine en `+0` sin una regla clara.
- Decisión de producto pendiente: la ruleta puede apuntar sólo a figuras apostadas, o incluir explícitamente una casilla `SIN PREMIO`. Se definirá antes de codificar este punto.
- Revisar los recorridos de Serpiente, Ruleta Loca y Tirada Gratis para usar tiempos específicos de evento y evitar que tres premios concatenados duren demasiado.
- Conservar la exclusión de `ONCE MORE` cuando un evento recorre símbolos gratuitos.

**Validación:** cada resultado tiene una causa visible en la lógica, no existen ramas inalcanzables y los eventos terminan con un ritmo consistente.

## Sprint E3 — Pruebas y balance

- Inyectar el selector aleatorio para forzar cada ruta de `ONCE MORE` en pruebas.
- Añadir pruebas de controlador para: Serpiente, Ruleta Loca, Tirada Gratis, interrupción durante espera y regreso a estado normal.
- Simular suficientes giros para revisar frecuencia de eventos, premios y retorno teórico antes de publicar cambios.
- Registrar de manera uniforme la estadística final de cada evento, sin duplicados.

**Validación:** pruebas automatizadas para todas las rutas; simulación revisada y sin cambios de saldo imposibles.

## Split posterior — Avisos de eventos

- Diseñar un aviso no intrusivo fuera del área ocupada por los LED de `DOBLAR`.
- Presentar inicio, progreso y resultado del evento sin tapar controles ni la calavera.
- Integrarlo sólo después de aprobar el contrato de eventos de los sprints E1–E3.

## Criterio de liberación

No se prepara una versión de Play hasta completar los sprints E1–E3, probarlos en teléfono y aprobar el comportamiento de los eventos. Este plan no genera ni requiere un AAB.
