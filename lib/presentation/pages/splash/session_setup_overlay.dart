import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/webview_cookie_sync.dart';
import '../../providers/session_setup_provider.dart';
import '../../routes/app_router.dart';

/// Pantalla de carga mostrada mientras el script en segundo plano completa la
/// sesión de AO3. Si algo falla, explica el motivo y ofrece abrir el navegador
/// manual; desde Inicio también queda un botón permanente para hacerlo.
class SessionSetupOverlay extends ConsumerWidget {
  const SessionSetupOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionSetupProvider);
    if (state.status == SessionSetupStatus.idle ||
        state.status == SessionSetupStatus.done) {
      return const SizedBox.shrink();
    }

    ref.listen(sessionSetupProvider, (previous, next) {
      if (next.status == SessionSetupStatus.error &&
          previous?.status != SessionSetupStatus.error &&
          next.message != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            context.showSnackBar(next.message!, isError: true);
          }
        });
      }
    });

    final isError = state.status == SessionSetupStatus.error;
    final bootstrap = isError ? null : state.bootstrap;
    final theme = context.theme;
    final scheme = context.colorScheme;

    return Material(
      color: scheme.surface,
      child: Stack(
        children: [
          if (bootstrap != null)
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              // WebView invisible para el usuario donde corre el script.
              // Carga la portada de AO3 directamente para evitar carreras con
              // una carga previa de about:blank.
              child: ExcludeSemantics(
                child: InAppWebView(
                  initialUrlRequest: URLRequest(
                    url: WebUri(WebViewCookieSync.ao3Origin),
                  ),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    domStorageEnabled: true,
                    javaScriptCanOpenWindowsAutomatically: false,
                  ),
                  onWebViewCreated: bootstrap.attach,
                  onLoadStop: (_, url) => bootstrap.noteLoadStop(url),
                  onReceivedError: (_, request, error) {
                    if (request.isForMainFrame ?? true) {
                      bootstrap.noteLoadError(error.description);
                    }
                  },
                ),
              ),
            ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isError)
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 64,
                          color: scheme.error,
                        )
                      else
                        Image.asset(
                          'assets/images/logo.png',
                          width: 92,
                          height: 92,
                          excludeFromSemantics: true,
                        ),
                      const SizedBox(height: 28),
                      Text(
                        isError ? 'AO3 setup paused' : 'Preparing AO3',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (isError) ...[
                        Text(
                          state.message ?? 'Could not confirm the AO3 session.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            ref.read(sessionSetupProvider.notifier).dismiss();
                            appRouter.push('/cloudflare-gate');
                          },
                          icon: const Icon(Icons.open_in_browser_rounded),
                          label: const Text('Open AO3 manually'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            context.showSnackBar(
                              state.message ?? 'AO3 setup is incomplete',
                              isError: true,
                            );
                            ref.read(sessionSetupProvider.notifier).dismiss();
                          },
                          child: const Text('Continue to Home'),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 24),
                        Text(
                          state.message ?? 'Confirming AO3 session…',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Accepting the AO3 terms and content notice',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 28),
                        TextButton(
                          onPressed: () =>
                              ref.read(sessionSetupProvider.notifier).dismiss(),
                          child: const Text('Skip for now'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
