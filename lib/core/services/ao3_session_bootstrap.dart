import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../utils/ao3_terms.dart';
import '../utils/webview_cookie_sync.dart';

/// Número de cookies observado en AO3 tras aceptar los términos de 2024 y
/// confirmar el aviso de contenido adulto en una obra.
const int kExpectedSessionCookies = 4;

/// Obra con aviso de contenido adulto usada para obtener el consentimiento
/// global de AO3 (cookie `view_adult`).
const String kAdultCheckPath = '/works/29362758';

bool sessionCookiesReady(int count) => count >= kExpectedSessionCookies;

class SessionSetupException implements Exception {
  const SessionSetupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class SessionSetupReport {
  const SessionSetupReport(this.cookies);
  final int cookies;
}

/// Ejecuta en segundo plano (un WebView de 1×1 sin interfaz para el usuario,
/// montado por la pantalla de carga) el procedimiento de consentimiento ya
/// autorizado: marcar las dos casillas de los términos de 2024, pulsar
/// «I agree/consent to these Terms» y confirmar «Yes, Continue» en el aviso de
/// contenido adulto.
///
/// No resuelve retos de Cloudflare: si aparece uno, aborta con un error
/// concreto para que el usuario lo complete manualmente.
class Ao3SessionBootstrap {
  final Completer<InAppWebViewController> _controllerReady =
      Completer<InAppWebViewController>();
  // Creado antes de montar el WebView: la primera carga de AO3 puede terminar
  // antes de que `run()` alcance a registrar un completer.
  Completer<void>? _loadDone = Completer<void>();
  bool _running = false;

  static const Duration _attachTimeout = Duration(seconds: 10);
  static const Duration _loadTimeout = Duration(seconds: 35);
  static const Duration _settleTimeout = Duration(seconds: 8);
  static const Duration _cookieTimeout = Duration(seconds: 12);

  /// Llamado por el WebView 1×1 de la pantalla de carga al crearse.
  void attach(InAppWebViewController controller) {
    if (!_controllerReady.isCompleted) _controllerReady.complete(controller);
  }

  /// Llamado en cada `onLoadStop` del WebView 1×1.
  void noteLoadStop(WebUri? url) {
    if (url?.host != 'archiveofourown.org') return;
    final pending = _loadDone;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  /// Cancela una espera en curso (por ejemplo al pulsar «Skip for now»).
  void cancel() {
    final pending = _loadDone;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  /// Llamado si falla la carga del documento principal (no de imágenes u otros
  /// recursos secundarios).
  void noteLoadError(String message) {
    final pending = _loadDone;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(
        SessionSetupException('AO3 could not be reached: $message'),
      );
    }
  }

  Future<SessionSetupReport> run({
    void Function(String message)? onProgress,
  }) async {
    if (_running) {
      throw const SessionSetupException('Session setup already running');
    }
    _running = true;
    try {
      final deadline = DateTime.now().add(const Duration(seconds: 120));
      onProgress?.call('Opening AO3…');
      final controller = await _controllerReady.future.timeout(_attachTimeout);
      await _waitLoad(_loadDone!.future, deadline);

      var consent = await _applyConsent(act: false, controller: controller);
      for (var i = 0; i < 3 && consent.stage == Ao3Consent.terms; i++) {
        _rejectChallenge(consent);
        onProgress?.call('Accepting AO3 terms…');
        consent = await _actAndWait(true, controller, deadline);
      }
      _rejectChallenge(consent);
      if (consent.stage == Ao3Consent.terms ||
          consent.stage == Ao3Consent.unknown) {
        throw SessionSetupException(consent.detail);
      }

      var count = await _cookieCount();
      if (sessionCookiesReady(count)) {
        return SessionSetupReport(count);
      }

      onProgress?.call('Confirming adult content notice…');
      await _navigate(kAdultCheckPath, controller, deadline);
      var adult = await _applyConsent(act: false, controller: controller);
      _rejectChallenge(adult);
      if (adult.stage == Ao3Consent.terms) {
        adult = await _actAndWait(true, controller, deadline);
        _rejectChallenge(adult);
      }
      if (adult.stage == Ao3Consent.adult) {
        adult = await _actAndWait(true, controller, deadline);
        _rejectChallenge(adult);
        if (adult.stage == Ao3Consent.adult) {
          throw const SessionSetupException(
            'Could not confirm the adult content notice on AO3',
          );
        }
      } else if (adult.stage == Ao3Consent.unknown) {
        throw SessionSetupException(adult.detail);
      }

      onProgress?.call('Saving AO3 session…');
      final limit = DateTime.now().add(_cookieTimeout);
      while (DateTime.now().isBefore(limit)) {
        count = await _cookieCount();
        if (sessionCookiesReady(count)) return SessionSetupReport(count);
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      throw SessionSetupException(
        'AO3 returned $count of $kExpectedSessionCookies session cookies. '
        'Open AO3 manually to finish the setup.',
      );
    } on TimeoutException {
      throw const SessionSetupException(
        'AO3 did not respond in time. Check your connection or open AO3 manually.',
      );
    } finally {
      _running = false;
    }
  }

  Future<void> _waitLoad(Future<void> future, DateTime deadline) async {
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      throw TimeoutException('AO3 load deadline exceeded');
    }
    await future.timeout(remaining < _loadTimeout ? remaining : _loadTimeout);
  }

  Future<void> _navigate(
    String path,
    InAppWebViewController controller,
    DateTime deadline,
  ) async {
    final load = Completer<void>();
    _loadDone = load;
    await controller.loadUrl(
      urlRequest: URLRequest(
        url: WebUri('${WebViewCookieSync.ao3Origin}$path'),
      ),
    );
    await _waitLoad(load.future, deadline);
  }

  Future<Ao3Consent> _applyConsent({
    required bool act,
    required InAppWebViewController controller,
  }) async {
    final raw = await controller.evaluateJavascript(
      source: ao3ConsentScript(act: act),
    );
    return Ao3Consent.parse(raw);
  }

  /// Prepara la espera de navegación ANTES de pulsar el botón, para no perder
  /// el `onLoadStop` si la página recarga inmediatamente.
  Future<Ao3Consent> _actAndWait(
    bool act,
    InAppWebViewController controller,
    DateTime deadline,
  ) async {
    final load = Completer<void>();
    _loadDone = load;
    final consent = await _applyConsent(act: act, controller: controller);
    if (!consent.acted) return consent;
    final remaining = deadline.difference(DateTime.now());
    final wait = remaining < _settleTimeout ? remaining : _settleTimeout;
    try {
      if (wait > Duration.zero) await load.future.timeout(wait);
    } on TimeoutException {
      // Sin recarga: se vuelve a inspeccionar la página en el llamador.
    }
    return _applyConsent(act: false, controller: controller);
  }

  void _rejectChallenge(Ao3Consent consent) {
    if (consent.isChallenge) {
      throw const SessionSetupException(
        'Cloudflare verification appeared. Open AO3 manually to complete it.',
      );
    }
  }

  Future<int> _cookieCount() async =>
      (await WebViewCookieSync.getNativeCookies()).length;
}
