import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/extensions/context_extensions.dart';
import '../pages/splash/splash_page.dart';
import '../pages/login/login_page.dart';
import '../pages/home/home_page.dart';
import '../pages/search/search_page.dart';
import '../pages/story_detail/story_detail_page.dart';
import '../pages/reader/reader_page.dart';
import '../pages/library/library_page.dart';
import '../pages/downloads/downloads_page.dart';
import '../pages/history/history_page.dart';
import '../pages/settings/settings_page.dart';
import '../pages/profile/profile_page.dart';
import '../pages/splash/cloudflare_gate.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// Rutas de la app.
///
/// Estructura: cinco pestañas (Inicio, Buscar, Biblioteca, Historial,
/// Ajustes) dentro de un [StatefulShellRoute] con barra inferior, y páginas de detalle
/// (obra, lector, descargas, perfil) en el navegador raíz: se abren encima de
/// todo y se cierran volviendo atrás, como en cualquier app de lectura.
final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
    GoRoute(
      path: '/cloudflare-gate',
      builder: (context, state) => const CloudflareGatePage(),
    ),

    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => HomeShell(shell: shell),
      branches: [
        for (final tab in AppTab.values)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: tab.path,
                builder: (_, _) => switch (tab) {
                  AppTab.home => const HomePage(),
                  AppTab.search => const SearchPage(),
                  AppTab.library => const LibraryPage(),
                  AppTab.history => const HistoryPage(),
                  AppTab.settings => const SettingsPage(),
                },
              ),
            ],
          ),
      ],
    ),

    // Detalle de obra: entra desde varias pestañas, siempre a pantalla completa.
    GoRoute(
      path: '/work/:workId',
      pageBuilder: (context, state) => _slideUpPage(
        state: state,
        child: StoryDetailPage(workId: _parseWorkId(state)),
      ),
    ),

    // Lector: sin transición llamativa, el texto ya es el protagonista.
    GoRoute(
      path: '/reader/:workId/:chapter',
      pageBuilder: (context, state) => _fadePage(
        state: state,
        child: ReaderPage(
          edition: state.uri.queryParameters['edition'],
          workId: _parseWorkId(state),
          initialOffset: double.tryParse(
            state.uri.queryParameters['offset'] ?? '',
          ),
          initialChapter:
              int.tryParse(state.pathParameters['chapter'] ?? '') ?? 1,
        ),
      ),
    ),

    GoRoute(
      path: '/downloads',
      pageBuilder: (context, state) =>
          _slideUpPage(state: state, child: const DownloadsPage()),
    ),
    GoRoute(
      path: '/profile',
      pageBuilder: (context, state) =>
          _slideUpPage(state: state, child: const ProfilePage()),
    ),
  ],
);

/// Un id de obra inválido no debe tumbar la app: se cae en la pantalla de
/// error con reintento en lugar de lanzar al parsear.
int _parseWorkId(GoRouterState state) =>
    int.tryParse(state.pathParameters['workId'] ?? '') ?? -1;

CustomTransitionPage<void> _slideUpPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<void> _fadePage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Pestañas de la barra inferior.
enum AppTab {
  home('/home', Icons.home_outlined, Icons.home_rounded, 'Home'),
  search('/search', Icons.search_rounded, Icons.search_rounded, 'Search'),
  library(
    '/library',
    Icons.local_library_outlined,
    Icons.local_library_rounded,
    'Library',
  ),
  history('/history', Icons.history_rounded, Icons.history_rounded, 'History'),
  settings('/settings', Icons.tune_rounded, Icons.tune_rounded, 'Settings');

  const AppTab(this.path, this.icon, this.selectedIcon, this.label);

  final String path;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Cada pestaña se monta al visitarla y conserva su posición y sus campos.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: context.colorScheme.outlineVariant),
          ),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (index) {
            if (index == shell.currentIndex) return;
            FocusScope.of(context).unfocus();
            shell.goBranch(index);
          },
          destinations: [
            for (final tab in AppTab.values)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
                tooltip: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}
