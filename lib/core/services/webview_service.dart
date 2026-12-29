import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../utils/trace.dart';
import 'ao3_access.dart';
import '../errors/exceptions.dart';

class WebViewService extends ChangeNotifier {
  InAppWebViewController? _controller;
  void Function(String url)? onInteractionRequired;
  bool _initialized = false;

  /// Disponibilidad real del WebView (controller atachado y vivo). La UI lo
  /// observa para mostrar "reconectando" en la ventana entre el desmontaje
  /// del gate y el remontaje del host 1x1.
  bool get isReady => isAvailable;

  /// Completer de la carga EN CURSO. Es por-request (se crea dentro de
  /// `_fetchHtmlInternal` y se consume ahí mismo): nunca un `onLoadStop`
  /// ajeno puede completar el futuro de otro fetch.
  Completer<void>? _activeLoad;

  final List<Future<void> Function()> _taskQueue = [];
  bool _isProcessing = false;

  Future<T> _runSerialized<T>(Future<T> Function() fn) async {
    final completer = Completer<T>();
    _taskQueue.add(() async {
      try {
        final v = await fn();
        Dbg.log('TRACE wvs: task done');
        completer.complete(v);
      } catch (e) {
        Dbg.log('TRACE wvs: task error $e');
        completer.completeError(e);
      }
    });
    if (!_isProcessing) {
      _isProcessing = true;
      _processQueue();
    }
    return completer.future;
  }

  Future<void> _processQueue() async {
    while (_taskQueue.isNotEmpty) {
      final task = _taskQueue.removeAt(0);
      await task();
    }
    _isProcessing = false;
  }

  bool get isAvailable => _initialized && _controller != null;

  void attachController(InAppWebViewController controller) {
    _controller = controller;
    _initialized = true;
    notifyListeners();
    dev.log('[WebViewService] Controller attached', name: 'ao3.debug');
  }

  /// Llamar al disponerse el widget dueño de [owner]. Solo libera el
  /// controller si el atachado actual ES [owner]: en el traspaso gate→host,
  /// el dispose del gate puede ejecutarse DESPUÉS de que el host ya atachó el
  /// suyo, y un detach incondicional mataba el controller nuevo (quedaba la
  /// app sin WebView: búsqueda y fallback muertos en silencio).
  void detachController(InAppWebViewController owner) {
    if (identical(_controller, owner)) {
      _controller = null;
      _initialized = false;
      notifyListeners();
      dev.log('[WebViewService] Controller detached', name: 'ao3.debug');
    }
  }

  /// Notificación de carga terminada que NO proviene de fetchHtml (p. ej. el
  /// host 1x1 o la página del gate). Si un fetch espera, se resuelve; si no,
  /// se ignora. Con completer por-request no hay ya ninguna carrera.
  void noteExternalLoadStop(WebUri? url) {
    final active = _activeLoad;
    if (active != null && !active.isCompleted) {
      Dbg.log('TRACE wvs: external loadStop -> resolving active fetch');
      active.complete();
    }
  }

  Future<String> fetchHtml(
    String url, {
    Duration timeout = const Duration(seconds: 30),
    bool diagnostics = true,
  }) {
    return _runSerialized(
      () => _fetchHtmlInternal(url, timeout: timeout, diagnostics: diagnostics),
    );
  }

  Future<String> _fetchHtmlInternal(
    String url, {
    required Duration timeout,
    required bool diagnostics,
  }) async {
    final controller = _controller;
    if (controller == null || !_initialized) {
      // Pasa por aquí tras desmontar el gate si el host aún no montó su
      // WebView: antes el error decía "not available" y el lector lo
      // mostraba como capítulo colgado.
      throw Exception('WebViewService has no attached controller');
    }

    dev.log(
      '[WebViewService] fetchHtml: navigating to $url',
      name: 'ao3.debug',
    );

    // Carga NATIVA y secuencial con completer POR-REQUEST: sólo esta carga
    // (o una notificación externa coincidente) resuelve el futuro. La versión
    // anterior usaba un completer global que cualquier onLoadStop (incluido el
    // del host al montarse y cargar la home) completaba, devolviendo HTML de
    // la página equivocada.
    final loadDone = Completer<void>();
    _activeLoad = loadDone;
    try {
      Dbg.log('TRACE wvs: loadUrl -> $url');
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
      Dbg.log('TRACE wvs: loadUrl returned, waiting onLoadStop');
      await loadDone.future.timeout(timeout);
      Dbg.log('TRACE wvs: onLoadStop received');
    } on TimeoutException {
      dev.log(
        '[WebViewService] TIMEOUT waiting for page load',
        name: 'ao3.debug',
      );
      throw Exception('WebView page load timed out');
    } catch (e) {
      dev.log('[WebViewService] Error during load: $e', name: 'ao3.debug');
      rethrow;
    } finally {
      _activeLoad = null;
    }

    // Un solo settle: la página ya terminó de cargar; esperas más largas no
    // aportan y encadenan segundos por capítulo.
    await Future.delayed(const Duration(milliseconds: 300));

    Dbg.log('TRACE wvs: getHtml start');
    final html = await controller.getHtml();
    Dbg.log('TRACE wvs: getHtml end');
    final result = html ?? '';
    final challenge =
        classifyAccess(status: 200, html: result) == Ao3Access.interaction;
    // Read visibility only: no click, consent or form submission on behalf of the reader.
    final notice = await controller.evaluateJavascript(
      source:
          r"""Array.from(document.querySelectorAll('#tos_prompt, #tos-agreement, #main .caution a[href*="view_adult"]')).some(e=>e.getClientRects().length>0 && getComputedStyle(e).visibility==='visible')""",
    );
    if (challenge || notice == true) {
      onInteractionRequired?.call(url);
      throw NetworkException(
        'Open AO3 verification, then try again.',
        code: 'AO3_VERIFICATION',
      );
    }
    Dbg.log('TRACE wvs: returning ${result.length} chars');

    dev.log(
      '[WebViewService] HTML length: ${result.length}',
      name: 'ao3.debug',
    );
    return result;
  }

  Future<String> getCookieString() async {
    if (!isAvailable) return '';
    try {
      final result = await _controller!.evaluateJavascript(
        source: 'document.cookie',
      );
      return result?.toString() ?? '';
    } catch (e) {
      dev.log('[WebViewService] Failed to get cookies: $e', name: 'ao3.debug');
      return '';
    }
  }
}
