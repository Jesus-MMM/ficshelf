import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../core/services/webview_service.dart';
import '../../core/utils/webview_cookie_sync.dart';
import 'database_provider.dart';

final webViewServiceProvider = Provider<WebViewService>((ref) {
  return WebViewService();
});

/// Estado del gate de Cloudflare / contenido adulto.
///
/// `true` (arranque): el WebView a pantalla completa vive DENTRO de la página
/// del gate (misma ruta, Column: WebView + barra) — garantía absoluta de que
/// los gestos (scroll/taps del challenge) llegan al WebView sin capas en medio.
///
/// `false`: gate completado. Esta página se desmonta y [AppWebViewHost] monta
/// el WebView en la raíz en modo 1x1 como fallback de red. La instancia se
/// recrea, pero NO la sesión: las cookies (cf_clearance, view_adult) viven en
/// el almacén nativo del SO (CookieManager en Android / WKWebsiteDataStore en
/// iOS), compartido por todas las instancias.
final gateActiveProvider = StateProvider<bool>((ref) => true);

/// true cuando hay un controller de WebView vivo atachado al servicio. Solo
/// informativo (el fallback lo comprueba antes de usarse); NINGUNA UI se
/// bloquea por esto.
final webViewReadyProvider = Provider<bool>((ref) {
  final service = ref.watch(webViewServiceProvider);
  // Reexpone el estado del ChangeNotifier como estado reactivo de Riverpod.
  void onChanged() => ref.notifyListeners();
  service.addListener(onChanged);
  ref.onDispose(() => service.removeListener(onChanged));
  return service.isAvailable;
});

/// WebView en modo "sesión en segundo plano" (1x1), montado en la raíz
/// (`app.dart`) SOLO cuando el gate ya pasó. No se usa Opacity 0 porque
/// algunos motores pausan el compositor de un WebView transparente.
///
/// Importante: arranca en `about:blank`. Si cargara la home de AO3, su
/// `onLoadStop` del arranque competiría con el primer `fetchHtml` del lector
/// (navega el mismo WebView) y devolvería HTML equivocado.
class AppWebViewHost extends ConsumerStatefulWidget {
  const AppWebViewHost({super.key});

  @override
  ConsumerState<AppWebViewHost> createState() => _AppWebViewHostState();
}

class _AppWebViewHostState extends ConsumerState<AppWebViewHost> {
  // Referencias capturadas mientras el widget está vivo: en dispose() NO se
  // puede usar `ref` (Riverpod lanza "Cannot use ref after disposed").
  WebViewService? _webViewService;
  InAppWebViewController? _ownController;

  @override
  void dispose() {
    // El WebView nativo se está destruyendo: liberar el controller ANTES de
    // que su callback `onDispose` lo haga. Solo se libera si el servicio
    // sigue apuntando al nuestro (comparación por identidad).
    final c = _ownController;
    if (c != null) _webViewService?.detachController(c);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      top: 0,
      width: 1,
      height: 1,
      child: InAppWebView(
        initialUrlRequest: URLRequest(url: WebUri('about:blank')),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          domStorageEnabled: true,
          supportZoom: false,
        ),
        onWebViewCreated: (controller) {
          final service = ref.read(webViewServiceProvider);
          _webViewService = service;
          _ownController = controller;
          service.attachController(controller);
          ref.read(ao3RemoteDataSourceProvider).attachWebView(service);
        },
        onLoadStop: (controller, url) async {
          ref.read(webViewServiceProvider).noteExternalLoadStop(url);
          await _syncSession();
        },
      ),
    );
  }

  /// Sincroniza cookies (incluida la HttpOnly cf_clearance) y User-Agent del
  /// WebView hacia Dio, tras cada carga completa.
  Future<void> _syncSession() async {
    try {
      final ds = ref.read(ao3RemoteDataSourceProvider);
      final jar = ds.session?.cookieJar;
      if (jar != null) {
        await WebViewCookieSync.injectIntoDio(jar);
      }
      if (ds.userAgentNeedsSync) {
        final ua = await WebViewCookieSync.getWebViewUserAgent();
        if (ua != null && ua.isNotEmpty) {
          await ds.setUserAgent(ua);
        }
      }
    } catch (_) {
      // Best-effort: las peticiones directas tienen su propio fallback vía
      // este mismo WebView.
    }
  }
}
