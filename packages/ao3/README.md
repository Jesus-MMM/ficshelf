# ao3_client

Módulo local de `ficshelf` para acceder a Archive of Our Own (archiveofourown.org).

**Origen:** copia modificada del paquete [`ao3` 0.0.33](https://pub.dev/packages/ao3/version/0.0.33) (licencia MIT, ver `LICENSE`). El commit inicial del repositorio (`b045bce`) corresponde exactamente al paquete publicado; los cambios de abajo se añadieron después.

**Versión:** `0.0.33+1` — `+1` indica parches locales sobre 0.0.33. **No se publica en pub.dev** (`publish_to: none`).

Se declara en el `pubspec.yaml` raíz como dependencia `path` directa (`ao3_client`), **sin `dependency_overrides`**: así una limpieza o regeneración de dependencias nunca puede sustituir este código por el paquete original de pub.dev.

## Parches locales respecto a `ao3` 0.0.33

- `lib/src/session.dart`
  - `setUserAgent` / `userAgent` para alinear el User-Agent de Dio con el WebView que completó el reto de Cloudflare (`cf_clearance` está ligado al UA).
  - Timeouts de conexión (10 s) y recepción (20 s) para evitar peticiones colgadas indefinidamente.
  - `validateStatus: (_) => true` para inspeccionar personalmente los códigos de error (403/429/503/525).
  - `authenticate()` envía las credenciales en el **cuerpo** del POST (`application/x-www-form-urlencoded`) en vez de en la query y comprueba la cookie `user_credentials` antes de marcar `isAuthed`; lanza `LoginError` si AO3/Cloudflare rechaza el login.
  - `getAuthenticityToken()` valida la respuesta JSON y lanza `LoginError` con mensaje útil si recibe HTML de Cloudflare.
  - `await` en `getSubscriptions` y `getBookmarks` (antes se lanzaban futuros sin esperar y podían devolver listas vacías); `getBookmarks(page:)` respeta la página pedida.
- `lib/src/requester.dart`
  - Timeouts (10 s / 20 s) y `validateStatus: (_) => true`.
- `lib/src/search.dart`
  - `fetchHtml` opcional en `search()` y `Search` para inyectar el HTML obtenido por WebView y saltar el bloqueo de Cloudflare.
  - Detección de respuestas 403/503/525 y del challenge de Cloudflare con mensajes explícitos y logs de diagnóstico.
- `lib/src/work.dart`
  - `datePublished` con setter y comprobación de `_soup` cargado; `dateUpdated` con parseo defensivo.
  - `reload({html:})` permite recargar una obra desde HTML externo (WebView) sin hacer otra petición Dio.
  - `loadChapters()` deduplica capítulos en vez de borrar la lista completa.
- `lib/src/common.dart`
  - `getWorkFromBanner` rellena también `datePublished` y evita `categories!` / `dateUpdated!` cuando falta algún campo.

## Cómo actualizar desde upstream

1. Descargar la versión deseada de `ao3` desde pub.dev y comparar `lib/` con este directorio.
2. Aplicar los cambios de arriba sobre la nueva base (o fusionar los parches que sigan siendo necesarios).
3. Subir la versión manteniendo el patrón `<version-upstream>+<n>` y actualizar `CHANGELOG.md`.
4. Ejecutar `flutter pub get`, `flutter analyze` y `flutter test` desde la raíz de `ficshelf`. Si el analizador sigue resolviendo el nombre antiguo dentro de este directorio, regenerar la configuración local con `dart pub get` desde `packages/ao3` (`.dart_tool/` no se versiona).
