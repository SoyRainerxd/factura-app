# Facturacion e-CF (Proyecto Final ITLA)

App Android en Flutter que emite facturas 31 y 32 en TesteCF usando la API del curso.
Autor: Rainer Cruz, matricula 2025-0061.

## Compilar

```bash
bash tool/setup.sh
# APK: build/app/outputs/flutter-apk/app-release.apk
```

O sin instalar nada: sube el repo a GitHub, crea un tag (`git tag v1.0.0 && git push --tags`)
y el workflow publica el APK en Releases.

## Antes de compilar

1. `lib/config.dart`: confirma `kMatricula` (esta como `20250061`; si el API la espera con guion, usa `2025-0061`).
2. `assets/icon.png`: reemplaza el icono provisional por uno con tu cara (1024x1024).
3. `lib/fields.dart`: nombres de campos que no estaban confirmados en el mandato.
   Compara con el Swagger (`/apix/docs/`) y el "Libro de llamadas" de la app de muestra.

## Modulos

| Modulo | Archivo |
|---|---|
| I Cuenta y sesion | `lib/screens/auth.dart`, `lib/api.dart` |
| II Clientes y productos | `lib/screens/catalog.dart` |
| III Emitir factura | `lib/screens/invoice_new.dart` |
| IV Mis facturas | `lib/screens/invoices.dart` |
| V Dashboard | `lib/screens/home.dart` |
| VI Camara y notas | `home.dart` (foto), `invoices.dart` (adjunto, nota de credito), `qr.dart` |
| VII Contenido y comunidad | `lib/screens/content.dart` |
| VIII Calidad | validaciones, indicadores de carga y errores en todo el codigo |
