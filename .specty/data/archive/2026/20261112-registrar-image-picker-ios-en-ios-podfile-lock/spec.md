---
kind: quick
---

# Registrar image_picker_ios en ios/Podfile.lock

## Objetivo

La compilación para el simulador de iOS falla con «Module 'image_picker_ios' not found» porque ios/Podfile.lock no incluye image_picker_ios, dependencia añadida en la épica «Leer el QR de una imagen». Se regenera con pod install para que compile.

## Archivos

- modificar ios/Podfile.lock — registrar image_picker_ios

## Tareas

- [x] T1: Regenerar ios/Podfile.lock con pod install
  - files: ios/Podfile.lock
  - verify: grep -q image_picker_ios ios/Podfile.lock

## Cierre

### Resumen

pod install registró image_picker_ios en ios/Podfile.lock (+6 líneas)
