import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'presentation/routes/app_router.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/providers/session_setup_provider.dart';
import 'presentation/providers/webview_provider.dart';
import 'presentation/pages/splash/session_setup_overlay.dart';
import 'presentation/widgets/common/shimmer_loading.dart';

class FicShelfApp extends ConsumerStatefulWidget {
  const FicShelfApp({super.key});

  @override
  ConsumerState<FicShelfApp> createState() => _FicShelfAppState();
}

class _FicShelfAppState extends ConsumerState<FicShelfApp>
    with SingleTickerProviderStateMixin {
  StreamSubscription<List<ConnectivityResult>>? _network;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  @override
  void initState() {
    super.initState();
    _network = Connectivity().onConnectivityChanged.listen((networks) {
      if (mounted &&
          networks.any((n) => n != ConnectivityResult.none) &&
          ref.read(accessProvider).status == Ao3Access.unavailable) {
        ref.read(accessProvider.notifier).check();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(sessionSetupProvider.notifier).start();
    });
  }

  late final ShimmerClock _shimmerClock = ShimmerClock(this);

  @override
  void dispose() {
    _network?.cancel();
    _shimmerClock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(appThemeProvider);
    ref.listen(accessProvider, (previous, next) {
      if (next.status != Ao3Access.interaction ||
          previous?.status == Ao3Access.interaction) {
        return;
      }
      if (ref.read(sessionSetupProvider).status == SessionSetupStatus.running) {
        return;
      }
      final path = appRouter.routeInformationProvider.value.uri.path;
      if (path == '/home' || path == '/cloudflare-gate') return;
      _messenger.currentState?.showSnackBar(
        SnackBar(
          content: const Text('AO3 needs confirmation'),
          action: SnackBarAction(
            label: 'Open AO3',
            onPressed: () => appRouter.push('/cloudflare-gate'),
          ),
        ),
      );
    });

    return SharedShimmerClock(
      clock: _shimmerClock,
      child: MaterialApp.router(
        scaffoldMessengerKey: _messenger,
        title: 'FicShelf',
        debugShowCheckedModeBanner: false,
        theme: theme,
        routerConfig: appRouter,
        builder: (context, child) {
          return Stack(
            children: [
              const AppWebViewHost(),
              KeyedSubtree(key: const ValueKey('navigator'), child: child!),
              const SessionSetupOverlay(),
            ],
          );
        },
      ),
    );
  }
}
