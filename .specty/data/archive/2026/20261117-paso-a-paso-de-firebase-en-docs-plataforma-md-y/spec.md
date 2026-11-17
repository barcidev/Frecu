---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C12
---

# Paso a paso de Firebase en `docs/plataforma.md` y declaraciones de datos de diagnóstico en `docs/tiendas.md`, depende de C10 y C11

## Objetivo

Que la persona que publica Frecu sepa activar Firebase Crashlytics (C6, C10, C11) con su propia cuenta, paso a paso en `docs/plataforma.md`, y qué declarar en Google Play y App Store por los informes de fallos en `docs/tiendas.md`.

## Fuera de alcance

- Crear el proyecto de Firebase, registrar las apps o descargar los archivos de configuración: lo hace la persona.
- Cambios de código, Gradle, Xcode o `.gitignore`.
- La política de privacidad (`docs/privacidad.md`): queda como pendiente aparte.
- Subida de símbolos (dSYM de iOS, NDK o mapeos de ofuscación de Android).

## Supuestos

- A1: Crashlytics, cuando está activo, envía a Google el informe del fallo (tipo, mensaje limpio y pila), datos del dispositivo (modelo, sistema, versión de la app) y un identificador de instalación de Firebase; no lleva registros, claves ni identificador de usuario (C6).
  - impacto: alto
- A2: En Play eso se declara como «Información y rendimiento de la app» (registros de fallos y diagnóstico) y, si el formulario lo pide, «ID de dispositivo u otros»; en App Store como «Diagnóstico → Datos de fallos», no vinculados a la identidad y sin rastreo. Se deja indicado que hay que compararlo con la guía vigente de Firebase y de cada tienda.

## Criterios de aceptación

- AC1: CUANDO alguien lee `docs/plataforma.md` ENTONCES encuentra una sección de Firebase Crashlytics con los pasos para crear el proyecto, registrar las apps con `com.frecu.frecu`, dónde dejar `android/app/google-services.json` e `ios/Runner/GoogleService-Info.plist`, que git los ignora, y que sin ellos la app compila con Crashlytics apagado.
  - test: manual
- AC2: CUANDO alguien lee esa sección ENTONCES sabe que la recolección arranca apagada en lo nativo (`firebase_crashlytics_collection_enabled`, `FirebaseCrashlyticsCollectionEnabled`), que Dart la enciende solo en release y cómo comprobar el primer informe.
  - test: manual
- AC3: CUANDO alguien prepara las fichas con `docs/tiendas.md` ENTONCES encuentra qué datos de diagnóstico declarar en Play y App Store si activa Crashlytics, y que sin configuración no se recoge nada.
  - test: manual

## Archivos

- modificar docs/plataforma.md — sección «Firebase Crashlytics (opcional)» con el paso a paso.
- modificar docs/tiendas.md — datos de diagnóstico en «Lo que sale de cada teléfono», Google Play, App Store y pendientes.

## Tareas

- [x] T1: Paso a paso de Firebase Crashlytics en la documentación de plataforma
  - files: docs/plataforma.md
  - ac: AC1, AC2
  - verify: grep -q 'GoogleService-Info.plist' docs/plataforma.md && grep -q 'google-services.json' docs/plataforma.md && grep -q 'FirebaseCrashlyticsCollectionEnabled' docs/plataforma.md
- [x] T2: Declaraciones de datos de diagnóstico en las tiendas
  - files: docs/tiendas.md
  - ac: AC3
  - verify: grep -q 'Crashlytics' docs/tiendas.md && grep -q 'Datos de fallos' docs/tiendas.md

## Cierre

### Resumen

`docs/plataforma.md` tiene la sección «Firebase Crashlytics (opcional)»: paso a paso para crear el proyecto, registrar `com.frecu.frecu` en Android e iOS, dónde dejar `google-services.json` y `GoogleService-Info.plist` (ignorados por git), cómo se enciende (plugins condicionados, recolección nativa apagada, Dart solo en release), qué se envía y cómo comprobar el primer informe. `docs/tiendas.md` explica los informes de fallos en «Lo que sale de cada teléfono», las declaraciones de diagnóstico para Play y App Store si se activa Crashlytics y el pendiente de decidirlo.

### Desviaciones

- Ninguna.

### Decisiones

- Las declaraciones de diagnóstico se condicionan a activar Crashlytics: sin configuración se mantiene «no recoge datos para su desarrollador».
- Se remite a la guía vigente de Firebase para cada tienda en vez de fijar el formulario como definitivo.

### Pendientes

- Si se activa Crashlytics, mencionar los informes de fallos en `docs/privacidad.md` (fuera de alcance de este corte).
- Comprobar a mano AC1–AC3 leyendo las secciones nuevas.
