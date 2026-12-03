---
kind: standard
---

# Formato de dos pruebas de la épica fluidez (`fr_details_test.dart`, `signaling_join_deadline_test.dart`)

## Objetivo

`dart format --output=none --set-exit-if-changed lib test integration_test` vuelve a pasar sin cambios (AC18 de la épica `20261202-fluidez-60-fps-y-fallos`). Dos pruebas que entraron en la épica (C3 y C8) quedaron con líneas que el formateador junta.

## Fuera de alcance

- Cambiar lo que comprueban las pruebas: solo espacios y saltos de línea.
- Cualquier otro archivo.

## Supuestos

- A1: Los dos cambios son solo de formato, sin efecto en el comportamiento (comprobado con `dart format --output=show`).

## Criterios de aceptación

- AC1: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed lib test integration_test` ENTONCES termina sin cambios, y las dos pruebas siguen pasando.

## Archivos

- modificar test/core/design/widgets/fr_details_test.dart — formato de `dart format`, sin cambiar lo que comprueba.
- modificar test/features/room/data/signaling_join_deadline_test.dart — formato de `dart format`, sin cambiar lo que comprueba.

## Tareas

- [x] T1: Aplicar `dart format` a las dos pruebas
  - files: test/core/design/widgets/fr_details_test.dart, test/features/room/data/signaling_join_deadline_test.dart
  - ac: AC1
  - verify: dart format --output=none --set-exit-if-changed lib test integration_test && flutter test test/core/design/widgets/fr_details_test.dart test/features/room/data/signaling_join_deadline_test.dart
  - type: fix

## Cierre

### Resumen

`dart format` aplicado a `fr_details_test.dart` y a `signaling_join_deadline_test.dart`. Solo cambian los saltos de línea y la sangría (con `git diff -w` quedan 2 líneas que se juntan). `dart format --output=none --set-exit-if-changed lib test integration_test` vuelve a pasar sin cambios, y las dos pruebas siguen en verde.

### Desviaciones

- Ninguna.

### Decisiones

- AC1 no tiene una prueba con su id: lo comprueba la verificación de la tarea (`dart format --set-exit-if-changed`).

### Pendientes

- Ninguno.
