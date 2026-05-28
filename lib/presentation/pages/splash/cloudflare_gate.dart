import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as inapp;
import 'package:cookie_jar/cookie_jar.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/database_provider.dart';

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
  inapp.InAppWebViewController? _controller;

  static const _targetUrl = 'https://archiveofourown.org/';

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(milliseconds: 800), (_) => _pollCookie());
    Timer(const Duration(seconds: 60), () {
      if (mounted && !_ready) {
        setState(() => _timeout = true);
        _pollTimer?.cancel();
        dev.log('[CF Gate] Timeout 60s', name: 'ao3.debug');
      }
    });
  }

  Future<String?> _getCookieString() async {
    if (_controller == null) return null;
    try {
      final result = await _controller!.evaluateJavascript(
        source: 'document.cookie',
      );
      return result?.toString();
    } catch (e) {
      dev.log('[CF Gate] JS eval error: $e', name: 'ao3.debug');
      return null;
    }
  }

  bool _hasCfClearance(String? cookieString) {
    if (cookieString == null || cookieString.isEmpty) return false;
    final cookies = cookieString.split(';');
    for (final c in cookies) {
      final trimmed = c.trim();
      if (trimmed.startsWith('cf_clearance=')) return true;
    }
    return false;
  }

  void _parseAndLogCookies(String? cookieString) {
    if (cookieString == null || cookieString.isEmpty) {
      if (mounted) setState(() => _cookiesFound = 0);
      return;
    }
    final cookies = cookieString.split(';');
    if (mounted) setState(() => _cookiesFound = cookies.length);
    for (final c in cookies) {
      final trimmed = c.trim();
      final eq = trimmed.indexOf('=');
      if (eq > 0) {
        final name = trimmed.substring(0, eq);
        final value = trimmed.substring(eq + 1);
        dev.log('[CF Gate] Cookie: $name=${value.substring(0, value.length.clamp(0, 20))}',
            name: 'ao3.debug');
      }
    }
  }

  Future<void> _injectCookiesFromJs(String? cookieString) async {
    if (cookieString == null || cookieString.isEmpty) return;
    try {
      final ds = ref.read(ao3RemoteDataSourceProvider);
      final jar = ds.session?.cookieJar;
      if (jar == null) return;
      final uri = Uri.parse(_targetUrl);
      final cookies = cookieString.split(';').map((c) {
        final trimmed = c.trim();
        final eq = trimmed.indexOf('=');
        if (eq <= 0) return null;
        final name = trimmed.substring(0, eq);
        final value = trimmed.substring(eq + 1);
        return Cookie(name, value)
          ..domain = '.archiveofourown.org'
          ..path = '/';
      }).whereType<Cookie>().toList();
      if (cookies.isNotEmpty) {
        jar.saveFromResponse(uri, cookies);
        dev.log('[CF Gate] ${cookies.length} cookies injected from JS', name: 'ao3.debug');
      }
    } catch (e) {
      dev.log('[CF Gate] Inject error: $e', name: 'ao3.debug');
    }
  }

  Future<void> _pollCookie() async {
    if (!mounted || _ready || _manualDone) return;
    try {
      final cookieString = await _getCookieString();
      if (mounted) {
        _parseAndLogCookies(cookieString);
      }
      if (_hasCfClearance(cookieString)) {
        dev.log('[CF Gate] cf_clearance found!', name: 'ao3.debug');
        await _injectCookiesFromJs(cookieString);
        if (mounted) {
          setState(() => _ready = true);
          _pollTimer?.cancel();
          await Future.delayed(const Duration(milliseconds: 600));
          if (mounted) context.go('/home');
        }
        return;
      }
    } catch (e) {
      dev.log('[CF Gate] Poll: $e', name: 'ao3.debug');
    }
  }

  Future<void> _injectCurrentCookies() async {
    final cookieString = await _getCookieString();
    await _injectCookiesFromJs(cookieString);
  }

  Future<void> _manualCheck() async {
    setState(() => _manualDone = true);
    try {
      final cookieString = await _getCookieString();
      dev.log('[CF Gate] Manual check cookies: $cookieString', name: 'ao3.debug');
      await _injectCookiesFromJs(cookieString);
      if (_hasCfClearance(cookieString)) {
        if (mounted) {
          setState(() => _ready = true);
          await Future.delayed(const Duration(milliseconds: 600));
          if (mounted) context.go('/home');
        }
        return;
      }
      if (mounted) {
        setState(() {
          _manualDone = false;
          _statusText = 'Still no cf_clearance cookie. Make sure the challenge is solved.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _manualDone = false;
          _statusText = 'Error: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: inapp.InAppWebView(
                initialUrlRequest: inapp.URLRequest(url: inapp.WebUri(_targetUrl)),
                initialSettings: inapp.InAppWebViewSettings(
                  javaScriptEnabled: true,
                  domStorageEnabled: true,
                  useWideViewPort: false,
                  useShouldOverrideUrlLoading: false,
                ),
                onWebViewCreated: (ctrl) {
                  _controller = ctrl;
                },
                onLoadStop: (ctrl, url) {
                  dev.log('[CF Gate] Loaded: $url', name: 'ao3.debug');
                },
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: const Offset(0, -2))],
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
                        Text('Connected! Entering app...', style: TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        if (!_timeout && !_manualDone)
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        if (!_timeout && !_manualDone) const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _timeout
                                ? 'Cloudflare challenge not detected. Try refreshing the page.'
                                : _statusText,
                            style: TextStyle(color: _timeout ? Colors.orange : null, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    if (_cookiesFound > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Cookies: $_cookiesFound found (polling for cf_clearance...)',
                            style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                      ),
                    const SizedBox(height: 10),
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
                          onPressed: () async {
                            await _injectCurrentCookies();
                            if (mounted) context.go('/home');
                          },
                          icon: const Icon(Icons.arrow_forward, size: 18),
                          label: const Text('Skip & Continue'),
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
