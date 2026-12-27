import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    // La sesión guardada ya NO se revalida aquí: se hace en la puerta de
    // Cloudflare (cloudflare_gate._continue), cuando las cookies del reto y el
    // User-Agent ya están en la jarra de Dio. Desde el splash el re-login
    // salía sin cf_clearance y podía recibir el reto aunque la sesión valiera.
    await Future<void>.delayed(Duration.zero);
    if (mounted) context.go('/cloudflare-gate');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_stories_rounded,
              size: 60,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('FicShelf', style: theme.textTheme.displayLarge),
          ],
        ),
      ),
    );
  }
}
