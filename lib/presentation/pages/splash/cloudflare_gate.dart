import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as inapp;
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/webview_service.dart';
import '../../../core/utils/webview_cookie_sync.dart';
import '../../providers/auth_provider.dart';
import '../../providers/database_provider.dart';
import '../../providers/webview_provider.dart';

/// Gate de Cloudflare / aceptación de contenido adulto.
///
/// Diseño a prueba de bloqueos de gestos: el WebView a pantalla completa vive
/// DENTRO de esta página (Column: WebView arriba + barra de estado abajo), sin
/// ninguna capa intermedia que pueda absorber los toques. El usuario scrollea
/// y acepta el form/challenge con total normalidad. Al pulsar "Continue", se
/// apaga [gateActiveProvider] (esta página se desmonta) y el [AppWebViewHost]
/// monta en la raíz el WebView en 1x1 como fallback de red. La sesión (cookies
/// del perfil nativo) se conserva entre instancias.
class CloudflareGatePage extends ConsumerStatefulWidget {
  const CloudflareGatePage({super.key});

  @override
  ConsumerState<CloudflareGatePage> createState() => _CloudflareGatePageState();
}

class _CloudflareGatePageState extends ConsumerState<CloudflareGatePage> {
  bool _ready = false;
  bool _timeout = false;
  bool _manualDone = false;
  String _statusText = 'Loading AO3...';
  int _cookiesFound = 0;
  Timer? _pollTimer;
  Timer? _timeoutTimer;

  /// El WebView se crea una sola vez: el polling de cookies no debe reconstruir
  /// `InAppWebView` ni reenviar `initialUrlRequest`/`initialSettings`.
  late final Widget _webView = _buildWebView();

  // Referencias capturadas mientras el widget está vivo: en dispose() NO se
  // puede usar `ref` (Riverpod lanza "Cannot use ref after disposed").
  WebViewService? _webViewService;
  inapp.InAppWebViewController? _ownController;

  @override
  void initState() {
    super.initState();
    _startPolling();
    if (ref.read(databaseProvider).chaptersBox.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final networks = await Connectivity().checkConnectivity();
        if (mounted && networks.contains(ConnectivityResult.none)) _offline();
      });
    }
  }

  void _offline() {
    _pollTimer?.cancel();
    _timeoutTimer?.cancel();
    ref.read(gateActiveProvider.notifier).state = false;
    context.go('/library');
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 1200),
      (_) => _pollCookie(),
    );
    _timeoutTimer = Timer(const Duration(seconds: 90), () {
      if (mounted && !_ready) {
        setState(() => _timeout = true);
        _pollTimer?.cancel();
        dev.log('[CF Gate] Timeout 90s', name: 'ao3.debug');
      }
    });
  }

  Future<void> _syncNow() async {
    final ds = ref.read(ao3RemoteDataSourceProvider);
    final jar = ds.session?.cookieJar;
    if (jar != null) {
      final n = await WebViewCookieSync.injectIntoDio(jar);
      if (mounted && _cookiesFound != n) {
        setState(() => _cookiesFound = n);
      }
    }
    if (ds.userAgentNeedsSync) {
      final ua = await WebViewCookieSync.getWebViewUserAgent();
      if (ua != null && ua.isNotEmpty) {
        await ds.setUserAgent(ua);
      }
    }
  }

  Future<void> _pollCookie() async {
    if (!mounted || _ready || _manualDone) return;
    final cookies = await WebViewCookieSync.getNativeCookies();
    if (WebViewCookieSync.hasCfClearance(cookies)) {
      dev.log('[CF Gate] cf_clearance found!', name: 'ao3.debug');
      await _syncNow();
      if (mounted) {
        setState(() => _ready = true);
        _pollTimer?.cancel();
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted) _continue();
      }
    } else {
      if (mounted && _cookiesFound != cookies.length) {
        setState(() => _cookiesFound = cookies.length);
      }
    }
  }

  /// Pasa a la app: sincroniza sesión, revalida la sesión guardada, apaga el
  /// gate (esta página se desmonta y el WebView global en 1x1 toma el relevo
  /// con la misma sesión nativa) y navega al home.
  Future<void> _continue() async {
    await _syncNow();
    // La revalidación va AQUÍ, no en el splash: es el primer punto donde la
    // jarra de Dio tiene cf_clearance y el User-Agent del WebView, así que el
    // re-login silencioso no vuelve a comerse el reto de Cloudflare.
    try {
      await ref.read(authStateProvider.notifier).checkAuth();
    } on Object {
      // Sin sesión guardada, o con la red en reto, la app arranca igual.
    }
    if (mounted) {
      ref.read(gateActiveProvider.notifier).state = false;
      context.go('/home');
    }
  }

  Future<void> _manualCheck() async {
    setState(() => _manualDone = true);
    await _syncNow();
    final cookies = await WebViewCookieSync.getNativeCookies();
    if (WebViewCookieSync.hasCfClearance(cookies)) {
      if (mounted) {
        setState(() => _ready = true);
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted) _continue();
      }
      return;
    }
    if (mounted) {
      setState(() {
        _manualDone = false;
        _statusText =
            'Still no cf_clearance cookie. Make sure the challenge is solved.';
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _timeoutTimer?.cancel();
    // Este widget es dueño del controller actual (su WebView fullscreen).
    // Solo se libera si el servicio SIGUE apuntando al nuestro: el dispose
    // puede correr después de que el host 1x1 atachó el suyo (traspaso
    // gate→host), y un detach incondicional mataba el controller nuevo.
    final c = _ownController;
    if (c != null) _webViewService?.detachController(c);
    super.dispose();
  }

  Widget _buildWebView() => inapp.InAppWebView(
    initialUrlRequest: inapp.URLRequest(
      url: inapp.WebUri(WebViewCookieSync.ao3Origin),
    ),
    initialSettings: inapp.InAppWebViewSettings(
      javaScriptEnabled: true,
      domStorageEnabled: true,
      supportZoom: false,
      useWideViewPort: false,
      useShouldOverrideUrlLoading: false,
    ),
    onWebViewCreated: (controller) {
      // Este es EL controlador de la app durante el gate.
      final service = ref.read(webViewServiceProvider);
      _webViewService = service;
      _ownController = controller;
      service.attachController(controller);
      ref.read(ao3RemoteDataSourceProvider).attachWebView(service);
    },
    onLoadStop: (controller, url) async {
      dev.log('[CF Gate] Loaded: $url', name: 'ao3.debug');
      ref.read(webViewServiceProvider).noteExternalLoadStop(url);
      await _syncNow();
    },
  );

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // El WebView ocupa toda la pantalla menos la barra: scroll y taps
            // fluyen directo a él (sin Stack ni capas encima).
            Expanded(child: _webView),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_ready)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Connected! Entering app...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        if (!_timeout && !_manualDone)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (!_timeout && !_manualDone)
                          const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _timeout
                                ? 'Cloudflare challenge not detected. Try refreshing the page.'
                                : _statusText,
                            style: TextStyle(
                              color: _timeout ? Colors.orange : null,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_cookiesFound > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Cookies: $_cookiesFound found (polling for cf_clearance...)',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    if (ref.read(databaseProvider).chaptersBox.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.offline_pin_outlined),
                        label: const Text('Read offline'),
                        onPressed: _offline,
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _manualDone ? null : _manualCheck,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Check Now'),
                        ),
                        const SizedBox(width: 16),
                        TextButton.icon(
                          onPressed: _continue,
                          icon: const Icon(Icons.arrow_forward, size: 18),
                          label: const Text('Continue'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
