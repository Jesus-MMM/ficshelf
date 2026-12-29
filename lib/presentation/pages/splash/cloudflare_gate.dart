import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/webview_cookie_sync.dart';
import '../../providers/webview_provider.dart';

/// Explicit, user-operated browser. Its navigation never completes a queued
/// search or chapter load in the separate background controller.
class CloudflareGatePage extends ConsumerStatefulWidget {
  const CloudflareGatePage({super.key});
  @override
  ConsumerState<CloudflareGatePage> createState() => _CloudflareGatePageState();
}

class _CloudflareGatePageState extends ConsumerState<CloudflareGatePage> {
  late final _url = WebUri(
    WebViewCookieSync.ao3Origin + ref.read(accessProvider).path,
  );
  int progress = 0;
  bool saving = false;
  InAppWebViewController? browser;

  Future<void> _finish() async {
    if (saving) return;
    setState(() => saving = true);
    await ref.read(accessProvider.notifier).check();
    if (!mounted) return;
    if (ref.read(accessProvider).status == Ao3Access.interaction) {
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'AO3 still needs verification. You can close this page and read offline.',
          ),
        ),
      );
      return;
    }
    _close();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        onPressed: _close,
        tooltip: 'Close',
        icon: const Icon(Icons.close),
      ),
      title: Text(
        'AO3 verification',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      actions: [
        IconButton(
          tooltip: 'Reload',
          onPressed: () => browser?.reload(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (progress < 100)
            LinearProgressIndicator(
              value: progress == 0 ? null : progress / 100,
            ),
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: _url),
              initialSettings: InAppWebViewSettings(domStorageEnabled: true),
              onWebViewCreated: (c) => browser = c,
              onProgressChanged: (_, value) {
                if (mounted) setState(() => progress = value);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _close,
                    child: const Text('Back to app'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: saving ? null : _finish,
                    child: Text(saving ? 'Checking…' : 'Done'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
