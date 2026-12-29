import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../core/services/webview_service.dart';
import '../../core/utils/webview_cookie_sync.dart';
import 'database_provider.dart';
import 'auth_provider.dart';
import '../../data/datasources/remote/ao3_remote_datasource.dart';
import '../../core/services/ao3_access.dart';
export '../../core/services/ao3_access.dart' show Ao3Access;

final webViewServiceProvider = Provider<WebViewService>((ref) {
  return WebViewService()
    ..onInteractionRequired = (url) =>
        ref.read(accessProvider.notifier).requireInteraction(url);
});

class AccessState {
  const AccessState(this.status, {this.path = '/'});
  final Ao3Access status;
  final String path;
}

final accessProvider = StateNotifierProvider<AccessNotifier, AccessState>(
  (ref) => AccessNotifier(ref),
);

class AccessNotifier extends StateNotifier<AccessState> {
  AccessNotifier(this.ref) : super(const AccessState(Ao3Access.checking));
  final Ref ref;
  int _revision = 0;
  void requireInteraction(String url) {
    final path = verificationPath(url);
    _revision++;
    if (state.status != Ao3Access.interaction || state.path != path) {
      state = AccessState(Ao3Access.interaction, path: path);
    }
  }

  Future<void> check() async {
    final revision = ++_revision;
    final path = state.path;
    if (state.status != Ao3Access.interaction) {
      state = AccessState(Ao3Access.checking, path: path);
    }
    final ds = ref.read(ao3RemoteDataSourceProvider);
    try {
      await syncBrowserSession(ds);
      if (!mounted || revision != _revision) return;
      final session = ds.session;
      if (session == null) throw StateError('No session');
      final response = await session
          .get(WebViewCookieSync.ao3Origin + path, followRedirects: false)
          .timeout(const Duration(seconds: 6));
      if (!mounted || revision != _revision) return;
      final status = classifyAccess(
        status: response.statusCode ?? 0,
        html: response.data?.toString() ?? '',
        mitigation: response.headers.value('cf-mitigated'),
      );
      state = AccessState(
        status,
        path: status == Ao3Access.available ? '/' : path,
      );
      if (status == Ao3Access.available && !ds.isAuthenticated) {
        unawaited(ref.read(authStateProvider.notifier).checkAuth());
      }
    } catch (_) {
      if (mounted && revision == _revision) {
        state = AccessState(Ao3Access.unavailable, path: path);
      }
    }
  }
}

Future<void> syncBrowserSession(Ao3RemoteDataSource ds) async {
  final jar = ds.session?.cookieJar;
  if (jar != null) await WebViewCookieSync.injectIntoDio(jar);
  if (ds.userAgentNeedsSync) {
    final ua = await WebViewCookieSync.getWebViewUserAgent();
    if (ua != null && ua.isNotEmpty) await ds.setUserAgent(ua);
  }
}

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
/// (`app.dart`), independiente de la verificación manual. No se usa Opacity 0 porque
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
          if (!mounted || url?.host != 'archiveofourown.org') return;
          ref.read(webViewServiceProvider).noteExternalLoadStop(url);
          await syncBrowserSession(ref.read(ao3RemoteDataSourceProvider));
        },
      ),
    );
  }
}
