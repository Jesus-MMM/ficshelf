import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'presentation/routes/app_router.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/providers/webview_provider.dart';
import 'presentation/widgets/common/shimmer_loading.dart';

/// Entry-point de la app.
///
/// [AppWebViewHost] monta el WebView "de sesión" (1x1, fallback de red) en la
/// raíz del árbol UNA VEZ completado el gate ([gateActiveProvider]). Durante
/// el gate, el WebView a pantalla completa vive dentro de la propia página del
/// gate (ver `cloudflare_gate.dart`). Las cookies viven en el perfil nativo
/// del SO, por lo que la sesión se conserva entre instancias.
///
/// NOTA: aquí NO se bloquea la UI esperando al host. La ruta directa (Dio con
/// cookies+UA ya sincronizados en el gate) no necesita WebView; el fallback
/// sólo se usa si hace falta y sus errores se muestran con Retry en el lector.
class FicShelfApp extends ConsumerStatefulWidget {
  const FicShelfApp({super.key});

  @override
  ConsumerState<FicShelfApp> createState() => _FicShelfAppState();
}

class _FicShelfAppState extends ConsumerState<FicShelfApp>
    with SingleTickerProviderStateMixin {
  late final ShimmerClock _shimmerClock = ShimmerClock(this);

  @override
  void dispose() {
    _shimmerClock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(appThemeProvider);
    final gateActive = ref.watch(gateActiveProvider);

    return SharedShimmerClock(
      clock: _shimmerClock,
      child: MaterialApp.router(
        title: 'FicShelf',
        debugShowCheckedModeBanner: false,
        theme: theme,
        routerConfig: appRouter,
        builder: (context, child) {
          return Stack(
            children: [
              // Keys estables: sin ellas, al pasar de 1 hijo (durante el gate) a
              // 2 (después), Flutter emparejaba por índice, no coincidían tipos
              // y DESMONTABA y recreaba el navegador entero (se perdía estado).
              if (!gateActive)
                const KeyedSubtree(
                  key: ValueKey('webview-host'),
                  child: AppWebViewHost(),
                ),
              KeyedSubtree(key: const ValueKey('navigator'), child: child!),
            ],
          );
        },
      ),
    );
  }
}
