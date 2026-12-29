import 'dart:async';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/ao3_session_bootstrap.dart';
import '../../core/utils/webview_cookie_sync.dart';
import 'webview_provider.dart';
import 'database_provider.dart';

enum SessionSetupStatus { idle, running, done, error }

class SessionSetupState {
  const SessionSetupState(
    this.status, {
    this.message,
    this.cookies,
    this.bootstrap,
  });
  final SessionSetupStatus status;
  final String? message;
  final int? cookies;
  final Ao3SessionBootstrap? bootstrap;
}

/// Prepara la sesión de AO3 al arrancar, mostrando una pantalla de carga
/// mientras el script en segundo plano acepta los avisos ya revisados por el
/// usuario y alcanza las 4 cookies.
final sessionSetupProvider =
    StateNotifierProvider<SessionSetupNotifier, SessionSetupState>(
      (ref) => SessionSetupNotifier(ref),
    );

class SessionSetupNotifier extends StateNotifier<SessionSetupState> {
  SessionSetupNotifier(this.ref)
    : super(const SessionSetupState(SessionSetupStatus.idle));
  final Ref ref;
  bool _started = false;
  bool _cancelled = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _cancelled = false;

    final networks = await Connectivity().checkConnectivity();
    if (!networks.any((n) => n != ConnectivityResult.none)) {
      // Sin conexión: nada de pantalla de carga, la lectura offline funciona.
      unawaited(ref.read(accessProvider.notifier).check());
      return;
    }

    final existing = (await WebViewCookieSync.getNativeCookies()).length;
    if (sessionCookiesReady(existing)) {
      await _syncSession();
      return;
    }

    // La autorización personal del desarrollador no se transfiere a lectores.
    if (kReleaseMode || !const bool.fromEnvironment('AO3_PERSONAL_SETUP')) {
      if (existing == 0) {
        ref
            .read(accessProvider.notifier)
            .requireInteraction(WebViewCookieSync.ao3Origin);
      } else {
        await _syncSession();
      }
      return;
    }
    final bootstrap = Ao3SessionBootstrap();
    state = SessionSetupState(
      SessionSetupStatus.running,
      message: 'Preparing your AO3 session…',
      bootstrap: bootstrap,
    );
    try {
      final report = await bootstrap.run(
        onProgress: (message) {
          if (mounted && !_cancelled) {
            state = SessionSetupState(
              SessionSetupStatus.running,
              message: message,
              bootstrap: bootstrap,
            );
          }
        },
      );
      if (_cancelled) return;
      await _syncSession();
      if (mounted && !_cancelled) {
        state = SessionSetupState(
          SessionSetupStatus.done,
          cookies: report.cookies,
        );
      }
    } catch (error) {
      if (mounted && !_cancelled) {
        state = SessionSetupState(
          SessionSetupStatus.error,
          message: error is SessionSetupException
              ? error.message
              : 'Could not prepare the AO3 session: $error',
        );
      }
    }
  }

  /// Reintento explícito (por ejemplo tras recuperar la conexión).
  Future<void> retry() async {
    _started = false;
    await start();
  }

  void dismiss() {
    _cancelled = true;
    state.bootstrap?.cancel();
    if (mounted) state = const SessionSetupState(SessionSetupStatus.idle);
  }

  Future<void> _syncSession() async {
    await syncBrowserSession(ref.read(ao3RemoteDataSourceProvider));
    if (mounted) await ref.read(accessProvider.notifier).check();
  }
}
