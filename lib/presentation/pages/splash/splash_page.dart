import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../providers/auth_provider.dart';

/// Pantalla de arranque.
///
/// Su trabajo es real: comprobar si hay una sesión guardada y llevar siempre a
/// la puerta de Cloudflare, que es la que valida la conexión con AO3. Si esa
/// comprobación fallara, no se queda en un splash infinito.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
    _initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    // La base de datos y el datasource ya se crean en main(); aquí sólo se
    // recupera la sesión guardada.
    try {
      await ref.read(authStateProvider.notifier).checkAuth();
    } on Object {
      // Sin sesión no hay nada más que hacer: la puerta se encarga del resto.
    }
    if (mounted) context.go('/cloudflare-gate');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Icon(
                  Icons.auto_stories_rounded,
                  size: 42,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ).animate().scale(
                delay: 100.ms,
                duration: 500.ms,
                curve: Curves.easeOutBack,
              ),
              const SizedBox(height: 24),
              Text(
                    'FicShelf',
                    style: AppTypography.display(
                      fontSize: 30,
                      color: theme.colorScheme.onSurface,
                    ),
                  )
                  .animate()
                  .fadeIn(delay: 250.ms)
                  .slideY(begin: 12, duration: 400.ms),
              const SizedBox(height: 6),
              Text(
                    'Fanfiction, offline and in order',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                  .animate()
                  .fadeIn(delay: 400.ms)
                  .slideY(begin: 8, duration: 400.ms),
              const SizedBox(height: 40),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ).animate().fadeIn(delay: 600.ms),
            ],
          ),
        ),
      ),
    );
  }
}
