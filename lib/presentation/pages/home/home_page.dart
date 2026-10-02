import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/history_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/library_provider.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/skeletons.dart';
import 'home_view.dart';

/// Inicio.
///
/// Orden de jerarquía pensado para volver a leer: primero lo que quedó a
/// medias, después lo guardado y por último el historial. Cuando no hay nada
/// guardado todavía, la pantalla no muestra listas vacías sino un punto de
/// entrada a la búsqueda.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            // Hay que invalidar las fuentes, no sólo el provider de la
            // pantalla: sus futures ya están resueltos y se reutilizarían.
            ref
              ..invalidate(favoritesProvider)
              ..invalidate(readingHistoryProvider)
              ..invalidate(continueReadingProvider)
              ..invalidate(homeProvider);
          },
          child: homeAsync.when(
            loading: () => const HomeSkeleton(),
            error: (error, _) => AppErrorView(
              error: error,
              onRetry: () => ref.invalidate(homeProvider),
            ),
            data: (state) => HomeView(state: state),
          ),
        ),
      ),
    );
  }
}

/// Esqueleto con la misma estructura que [HomeView].
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ShimmerLoading(height: 26, width: 150, borderRadius: 8),
              const SizedBox(height: 14),
              const ShimmerLines(
                count: 2,
                height: 12,
                lastWidthFactor: 0.5,
                spacing: 8,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: ShimmerLoading(height: 22, width: 140, borderRadius: 6),
        ),
        const SizedBox(height: 12),
        const WorkRailSkeleton(),
        const SizedBox(height: 28),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: ShimmerLoading(height: 22, width: 160, borderRadius: 6),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ShimmerLoading(height: 72, borderRadius: 18),
          ),
      ],
    );
  }
}
