## 0.0.33+1

Módulo local `ao3_client`, basado en `ao3` 0.0.33 de pub.dev (ver `README.md`).
Renombrado y declarado como dependencia `path` directa de `ficshelf` sin
`dependency_overrides` para proteger los parches locales.

- `session.dart`: `setUserAgent`, timeouts, login por body con `LoginError`,
  comprobación de `user_credentials`, `getAuthenticityToken` defensivo y `await`
  en `getSubscriptions`/`getBookmarks`.
- `requester.dart`: timeouts y `validateStatus` amplio.
- `search.dart`: inyección de `fetchHtml` para WebView/Cloudflare y manejo de
  errores de Cloudflare.
- `work.dart`: `datePublished` con setter, `reload(html:)`, `loadChapters` sin
  duplicados y parseo defensivo de fechas.
- `common.dart`: `datePublished` en resultados de búsqueda y campos opcionales
  sin `!`.

## 0.0.1

- Initial version.

# 0.0.4
- Removed mirrors for compatibility with android

# 0.0.5
- Removed unused import

# 0.0.6
- Load work instance in search results

# 0.0.7
- Fixed bug in Work related to getting multiple fields

# 0.0.8
- Fixed bug in WorkFromBanner

# 0.0.16
- Migrated from 'http' package to the more robust and feature-rich 'dio' package 
- Added Authentication to AO3

# 0.0.19
- Added function to load the chapter as needed

# 0.0.21
- Added function to search tags

# 0.0.23
- Added function to search relationships
- Changed the way the searchFandoms function works

# 0.0.24
- Fixed bug in getBookmarks

# 0.0.26
- Fixed bug in getHistory

# 0.0.27
- getHistory and getBookmarks now use session 

# 0.0.28
- Added function to get bookmark status of a work

# 0.0.30
- Bug fixes in deleteBookmark and unsubscribe functions

# 0.0.31
- Fix: Work with single chapter now loads correctly