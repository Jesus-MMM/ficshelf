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

  static const _targetUrl = 'https://archiveofourown.org/';

  @override
  void initState() {
    super.initState();
    _startPolling();
    Timer(const Duration(seconds: 25), () {
      if (mounted && !_ready) {
        setState(() => _timeout = true);
        dev.log('[CF Gate] Timeout 25s', name: 'ao3.debug');
      }
    });
  }

  void _startPolling() {
    Future.delayed(const Duration(seconds: 2), _pollCookie);
  }

  Future<void> _pollCookie() async {
    for (int i = 0; i < 60; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted || _ready) return;
      try {
        final raw = await inapp.CookieManager.instance().getCookies(
          url: inapp.WebUri(_targetUrl),
        );
        if (raw.any((c) => c.name == 'cf_clearance')) {
          dev.log('[CF Gate] cf_clearance after ${(i + 2) * 500}ms',
              name: 'ao3.debug');
          await _injectCookies(raw);
          if (mounted) {
            setState(() => _ready = true);
            await Future.delayed(const Duration(milliseconds: 400));
            if (mounted) context.go('/home');
          }
          return;
        }
      } catch (e) {
        dev.log('[CF Gate] Poll: $e', name: 'ao3.debug');
      }
    }
    if (mounted && !_ready) {
      setState(() => _timeout = true);
    }
  }

  Future<void> _injectCookies(List<inapp.Cookie> raw) async {
    try {
      final ds = ref.read(ao3RemoteDataSourceProvider);
      final jar = ds.session?.cookieJar;
      if (jar == null) return;
      final uri = Uri.parse(_targetUrl);
      final cookies = raw.map((c) => Cookie(c.name, c.value?.toString() ?? '')
        ..domain = c.domain
        ..path = c.path ?? '/'
        ..secure = c.isSecure ?? false
        ..httpOnly = c.isHttpOnly ?? false).toList();
      jar.saveFromResponse(uri, cookies);
      dev.log('[CF Gate] ${cookies.length} cookies injected', name: 'ao3.debug');
    } catch (e) {
      dev.log('[CF Gate] Inject error: $e', name: 'ao3.debug');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          inapp.InAppWebView(
            initialUrlRequest: inapp.URLRequest(url: inapp.WebUri(_targetUrl)),
            initialSettings: inapp.InAppWebViewSettings(
              javaScriptEnabled: true,
              domStorageEnabled: true,
              useWideViewPort: false,
              useShouldOverrideUrlLoading: false,
            ),
            onLoadStop: (ctrl, url) {
              dev.log('[CF Gate] Loaded: $url', name: 'ao3.debug');
            },
          ),
          Container(
            color: Colors.black.withValues(alpha: 0.85),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80, height: 80,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                    ),
                    child: const Icon(Icons.shield_outlined, size: 40, color: Colors.white),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _ready ? 'Connected!' : _timeout ? 'Connection timed out' : 'Verifying connection to AO3...',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  if (!_ready && !_timeout) ...[
                    const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                    const SizedBox(height: 16),
                    Text(
                      'This should take a few seconds...',
                      style: TextStyle(color: Colors.grey[400], fontSize: 14),
                    ),
                  ],
                  if (_timeout) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Could not bypass Cloudflare.\nSome features may not work correctly.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[400], fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => context.go('/home'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                      child: const Text('Continue Anyway'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
