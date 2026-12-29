import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/extensions/context_extensions.dart';

import '../pages/login/login_page.dart';
import '../pages/home/home_page.dart';
import '../pages/search/search_page.dart';
import '../pages/search/catalog_page.dart';
import '../../data/datasources/remote/ao3_catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/search_provider.dart';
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
  initialLocation: '/home',
  routes: [
    GoRoute(
      path: '/fandoms',
      builder: (_, state) {
        final medium = state.uri.queryParameters['medium'];
        return CatalogPageView(
          medium: medium != null && isMediumPath(medium) ? medium : null,
        );
      },
    ),
    GoRoute(
      path: '/tags',
      builder: (_, state) => CatalogPageView(
        tags: true,
        fandom: state.uri.queryParameters['fandom'],
        initialType: state.uri.queryParameters['type'] == 'fandom'
            ? CatalogType.fandom
            : CatalogType.tag,
      ),
    ),
    GoRoute(
      path: '/catalog-works',
      builder: (_, state) {
        final parameters = state.uri.queryParameters;
        final type = CatalogType.values.firstWhere(
          (t) => t.name == parameters['type'],
          orElse: () => CatalogType.tag,
        );
        final filters = type.works(
          parameters['name'] ?? '',
          fandom: parameters['fandom'],
        );
        return ProviderScope(
          overrides: [searchProvider.overrideWith(SearchNotifier.new)],
          child: SearchPage(catalogFilters: filters),
        );
      },
    ),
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

    for (final section in librarySections)
      GoRoute(
        path: section.path,
        pageBuilder: (_, state) => _slideUpPage(
          state: state,
          child: ShelfPage(section: section),
        ),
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
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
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
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        MediaQuery.disableAnimationsOf(context)
        ? child
        : FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
            child: child,
          ),
  );
}

/// Pestañas de la barra inferior.
enum AppTab {
  home('/home', Icons.home_outlined, Icons.home_rounded, 'Home'),
  search('/search', Icons.search_rounded, Icons.search_rounded, 'Search'),
  library(
    '/library',
    Icons.collections_bookmark_outlined,
    Icons.collections_bookmark_rounded,
    'Library',
  ),
  history('/history', Icons.history_rounded, Icons.history_rounded, 'History'),
  settings(
    '/settings',
    Icons.settings_outlined,
    Icons.settings_rounded,
    'Settings',
  );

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
      body: _TabEntrance(index: shell.currentIndex, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: context.colorScheme.outlineVariant),
          ),
        ),
        child: NavigationBar(
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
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

// Mantener el mismo árbol de navegación conserva los campos y el scroll.
class _TabEntrance extends StatefulWidget {
  const _TabEntrance({required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  State<_TabEntrance> createState() => _TabEntranceState();
}

class _TabEntranceState extends State<_TabEntrance>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
    value: 1,
  );
  @override
  void didUpdateWidget(_TabEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? const AlwaysStoppedAnimation<double>(1)
        : _controller.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: motion.drive(Tween(begin: .48, end: 1.0)),
      child: SlideTransition(
        position: motion.drive(
          Tween(begin: const Offset(0, .015), end: Offset.zero),
        ),
        child: widget.child,
      ),
    );
  }
}
