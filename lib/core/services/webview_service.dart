import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class WebViewService {
  InAppWebViewController? _controller;
  bool _initialized = false;
  Completer<void>? _loadCompleter;

  final List<Future<void> Function()> _taskQueue = [];
  bool _isProcessing = false;

  Future<T> _runSerialized<T>(Future<T> Function() fn) async {
    final completer = Completer<T>();
    _taskQueue.add(() async {
      try {
        completer.complete(await fn());
      } catch (e) {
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
    dev.log('[WebViewService] Controller attached', name: 'ao3.debug');
  }

  void detachController() {
    _controller = null;
    _initialized = false;
  }

  void onPageLoadStop() {
    if (_loadCompleter != null && !_loadCompleter!.isCompleted) {
      _loadCompleter!.complete();
    }
  }

  Future<String> fetchHtml(String url, {Duration timeout = const Duration(seconds: 30), bool diagnostics = true}) async {
    return _runSerialized(() => _fetchHtmlInternal(url, timeout: timeout, diagnostics: diagnostics));
  }

  Future<String> _fetchHtmlInternal(String url, {required Duration timeout, required bool diagnostics}) async {
    if (!isAvailable) {
      throw Exception('WebViewService not available');
    }

    dev.log('[WebViewService] fetchHtml: navigating to $url', name: 'ao3.debug');

    try {
      _loadCompleter = Completer<void>();
      await _controller!.evaluateJavascript(source: "window.location.href = ${jsonEncode(url)}");
      await _loadCompleter!.future.timeout(timeout);
    } on TimeoutException {
      _loadCompleter = null;
      dev.log('[WebViewService] TIMEOUT waiting for page load', name: 'ao3.debug');
      throw Exception('WebView page load timed out');
    } catch (e) {
      _loadCompleter = null;
      dev.log('[WebViewService] Error during load: $e', name: 'ao3.debug');
      rethrow;
    }
    _loadCompleter = null;

    if (!diagnostics) {
      // Minimal wait for non-diagnostic requests
      await Future.delayed(const Duration(milliseconds: 500));
      final html = await _controller!.getHtml();
      return html ?? '';
    }

    await Future.delayed(const Duration(seconds: 3));

    final title = await _controller!.evaluateJavascript(
      source: 'document.title',
    );
    dev.log('[WebViewService] Page title: $title', name: 'ao3.debug');

    try {
      final currentUrl = await _controller!.getUrl();
      dev.log('[WebViewService] Current URL: $currentUrl', name: 'ao3.debug');
    } catch (_) {}

    final actualLen = await _controller!.evaluateJavascript(
      source: 'document.documentElement.outerHTML.length',
    );
    dev.log('[WebViewService] outerHTML.length in JS: $actualLen', name: 'ao3.debug');

    final articleCount = await _controller!.evaluateJavascript(
      source: "document.querySelectorAll(\"li[role='article']\").length",
    );
    dev.log('[WebViewService] Article count in JS: $articleCount', name: 'ao3.debug');

    final noResults = await _controller!.evaluateJavascript(
      source: "Array.from(document.querySelectorAll('p')).some(p => p.textContent.includes('No results found'))",
    );
    dev.log('[WebViewService] No results found in JS: $noResults', name: 'ao3.debug');

    final olExists = await _controller!.evaluateJavascript(
      source: "document.querySelector('ol.work.index.group') !== null",
    );
    dev.log('[WebViewService] ol.work.index.group exists: $olExists', name: 'ao3.debug');

    final bodyText = await _controller!.evaluateJavascript(
      source: "document.body.innerText.substring(0, 2000)",
    );
    dev.log('[WebViewService] Body text (first 2000 chars): $bodyText', name: 'ao3.debug');
    final bodyHtmlLen = await _controller!.evaluateJavascript(
      source: "document.body.innerHTML.length",
    );
    dev.log('[WebViewService] body.innerHTML.length: $bodyHtmlLen', name: 'ao3.debug');
    final bodyHtmlStart = await _controller!.evaluateJavascript(
      source: "document.body.innerHTML.substring(0, 800)",
    );
    dev.log('[WebViewService] body.innerHTML start (800 chars): $bodyHtmlStart', name: 'ao3.debug');

    final html = await _controller!.getHtml();
    final result = html ?? '';

    dev.log('[WebViewService] HTML length: ${result.length}', name: 'ao3.debug');
    if (result.isNotEmpty) {
      dev.log('[WebViewService] HTML preview (first 600 chars): ${result.length > 600 ? result.substring(0, 600) : result}',
          name: 'ao3.debug');
    } else {
      dev.log('[WebViewService] HTML is EMPTY or null', name: 'ao3.debug');
    }

    return result;
  }

  Future<String> getCookieString() async {
    if (!isAvailable) return '';
    try {
      final result = await _controller!.evaluateJavascript(source: 'document.cookie');
      return result?.toString() ?? '';
    } catch (e) {
      dev.log('[WebViewService] Failed to get cookies: $e', name: 'ao3.debug');
      return '';
    }
  }
}
