# app_SISFE

App móvil Android (Flutter) de facturación electrónica para el Proyecto Final de ITLA. Consume la API del curso
`https://factura.ia3x.com/apix` (e-CF reales en DGII TesteCF, sin validez fiscal). La entrega es un **APK instalable**.

- Especificación de la API (fuente de verdad de nombres de campo): `docs/openapi.yaml`. Léela antes de inventar un campo.
- Rúbrica y app de muestra: https://factura.ia3x.com/final/ (cada módulo cuenta solo si funciona en el APK y sus llamadas aparecen en la bitácora del portal).
- SDK: Flutter 3.50.2 / Dart 3.14 (`sdk: ^3.14.0`).

## Reparto del trabajo
- **Compañera (`feature/eri`)**: auth, clientes/productos, emitir factura, mis facturas (`lib/features/{auth,clientes_productos,emitir,facturas}`, `lib/models`).
- **Gabriel (`feature/gabriel`)**: dashboard, cámara/notas/perfil/QR, comunidad (noticias, videos, foro), extras (tasas, Mi empresa, modo oscuro) y calidad general.
- **Antes de editar** archivos de ella o compartidos (`lib/main.dart`, `lib/core/**`, `lib/models/**`, `pubspec.yaml`, `AndroidManifest.xml`) hay que coordinarlo. Los cambios deben ser mínimos y aditivos.
- **No hacer `git commit` ni `git push` sin luz verde explícita de Gabriel.**

## Convenciones de código (las del código existente)
- Importar `package:material_ui/material_ui.dart`, **no** `package:flutter/material.dart`.
- Todo el texto de UI, nombres de clases/variables y mensajes en español (`Cargando`, `PantallaVacia`, `mostrarError`…).
- Las llamadas HTTP van **solo** por `ApiClient` (`lib/core/api_client.dart`): `get/post/put/delete`, `descargarPdf`. Lanza `ApiException` con el `error` del API; el 401 con sesión ya vuelve al login solo; el 429 incluye `reintentar_en` (mostrar el mensaje, no reintentar en bucle).
- Mostrar errores con `mostrarError(context, e)`, cargas con el widget `Cargando`, montos con `dinero()` (`lib/core/widgets/ui_helpers.dart`).
- Token y sesión en `StorageService` (`flutter_secure_storage`). Nunca escribir tokens a mano.
- Antes de usar `context` o `setState` tras un `await`, comprobar `mounted`.
- Formularios con `Form` + `GlobalKey<FormState>` + `validator`.
- Estados de factura de la API: `enviado`, `aceptado`, `aceptado_obs`, `rechazado` (no existe `aceptado_condicional`). Verde = aceptada, naranja = enviada/pendiente, rojo = rechazada.
- Estructura: `lib/core/` (api, tema, servicios, widgets), `lib/models/`, `lib/features/<modulo>/` (una carpeta por módulo).
- Navegación: `lib/core/home_screen.dart` tiene el menú lateral (Drawer) con la lista de módulos.

## Reglas de la API que importan
- Matrícula del equipo en `lib/core/config.dart` (la del capitán, registrada en el foro); tras el login se usa el token en el mismo header `Authorization` (sin `Bearer`).
- Facturas llevan ubicación GPS real (`latitud`, `longitud`).
- Imágenes: `multipart/form-data` (campo `foto` para perfil, `archivo` para adjuntos), máx. 6 MB; comprimir antes de subir.
- Límites: 120 llamadas/min, 10 emisiones/min (200/día), 20 logins/min. No hacer pruebas en bucle ni emitir cientos de facturas.

## Comandos
- `flutter pub get` · `flutter analyze` (debe quedar en 0 issues) · `flutter test`
- `flutter run` (emulador o teléfono) · `flutter build apk --release`

## Hooks locales (solo en la máquina de Gabriel, `.claude/` está excluido de git)
- Pide confirmación al editar archivos de la compañera o compartidos.
- Tras editar un `.dart` ejecuta `dart format` y `dart analyze` sobre ese archivo.
