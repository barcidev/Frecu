---
kind: quick
---

# Detectar zona Wi-Fi manual en wlanN por prefijo de IP

## Objetivo

Cuando un anfitrión Android abre una frecu local con su zona Wi-Fi manual en una interfaz `wlanN` (sin la red creada por Frecu), la frecu se clasifica hoy como Wi-Fi compartida que admite traspaso. Detectar `wlanN` con prefijo típico de zona Wi-Fi de Android (`192.168.43.` y `192.168.49.`) como `LanKind.hotspot` para tratarla como red propia que no admite traspaso y priorizarla frente a otra Wi-Fi.

## Archivos

- modificar lib/core/network/lan_address.dart — clasificar `wlanN` con prefijo típico de zona Wi-Fi de Android (`192.168.43.` o `192.168.49.`) como `LanKind.hotspot`
- modificar test/core/network/lan_address_test.dart — pruebas unitarias de `lanKindOf` y `selectLanAddress` para `wlanN` con prefijo de zona Wi-Fi de Android
- modificar test/features/room/data/host_network_test.dart — prueba unitaria de red propia sin traspaso en `wlanN` con zona Wi-Fi manual

## Tareas

- [x] T1: Detectar `wlanN` con prefijo de zona Wi-Fi de Android como `LanKind.hotspot` y añadir pruebas unitarias
  - files: lib/core/network/lan_address.dart, test/core/network/lan_address_test.dart, test/features/room/data/host_network_test.dart
  - verify: flutter test test/core/network/lan_address_test.dart test/core/network/lan_address_prefer_test.dart test/features/room/data/host_network_test.dart

## Cierre

### Resumen

Clasifica wlanN con prefijo de zona Wi-Fi de Android (192.168.43. y 192.168.49.) como LanKind.hotspot y agrega pruebas unitarias
