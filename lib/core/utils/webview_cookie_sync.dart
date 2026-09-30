import 'dart:developer' as dev;
import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as inapp;

/// Utilidades para pasar la sesión del WebView (donde el usuario completa el
/// form/retos de Cloudflare y acepta el aviso de contenido adulto) hacia las
/// peticiones directas de Dio.
///
/// Punto clave: la cookie `cf_clearance` está ligada al User-Agent y a la IP.
/// Si Dio usa un UA distinto al del WebView, Cloudflare sigue bloqueando aunque
/// las cookies estén presentes; por eso esta clase también alinea el UA.
class WebViewCookieSync {
  WebViewCookieSync._();

  static const String ao3Origin = 'https://archiveofourown.org';
  static const String ao3Domain = '.archiveofourown.org';
  static final Uri ao3Uri = Uri.parse(ao3Origin);

  /// Lee TODAS las cookies del perfil nativo del WebView para AO3.
  /// A diferencia de `document.cookie`, aquí SÍ aparecen las HttpOnly
  /// como `cf_clearance`.
  static Future<List<inapp.Cookie>> getNativeCookies() async {
    try {
      final byUrl = await inapp.CookieManager.instance().getCookies(
            url: inapp.WebUri(ao3Origin),
          );
      return byUrl.where((c) => c.name.isNotEmpty).toList();
    } catch (e) {
      dev.log('[CookieSync] Error reading native cookies: $e', name: 'ao3.debug');
      return const [];
    }
  }

  static bool hasCfClearance(List<inapp.Cookie> cookies) {
    return cookies.any((c) => c.name == 'cf_clearance' && (c.value?.isNotEmpty ?? false));
  }

  /// Copia las cookies del WebView al [CookieJar] que usa Dio, para que las
  /// peticiones directas viajen con la misma sesión aprobada.
  static Future<int> injectIntoDio(CookieJar jar) async {
    try {
      final cookies = await getNativeCookies();
      final valid = cookies
          .where((c) => c.name.isNotEmpty && (c.value?.isNotEmpty ?? false))
          .map((c) => Cookie(c.name, c.value!)
            ..domain = ao3Domain
            ..path = '/')
          .toList();
      if (valid.isNotEmpty) {
        await jar.saveFromResponse(ao3Uri, valid);
        dev.log('[CookieSync] ${valid.length} cookies -> Dio jar', name: 'ao3.debug');
      }
      return valid.length;
    } catch (e) {
      dev.log('[CookieSync] Inject error: $e', name: 'ao3.debug');
      return 0;
    }
  }

  /// User-Agent real del WebView; se usa para alinear el de Dio.
  static Future<String?> getWebViewUserAgent() async {
    try {
      return await inapp.InAppWebViewController.getDefaultUserAgent();
    } catch (_) {
      return null;
    }
  }
}
