import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/user_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/webview_provider.dart';
import '../../providers/database_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/history_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/work_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/common/responsive_content.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/stat_pill.dart';

/// Perfil y sesión de AO3.
///
/// Muestra los datos reales del usuario que devuelve la API (sin `toString()`
/// sobre objetos opacos) y deja el borrado de datos locales detrás de una
/// confirmación explícita, porque es la única acción irreversible de la app.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          ResponsiveContent(child: _IdentityCard(user: user)),
          ResponsiveContent(
            child: ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('AO3 connection'),
              subtitle: Text(switch (ref.watch(accessProvider).status) {
                Ao3Access.checking => 'Checking…',
                Ao3Access.available => 'Connected',
                Ao3Access.interaction => 'Confirmation required',
                Ao3Access.unavailable => 'Could not confirm access',
              }),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => context.push('/cloudflare-gate'),
            ),
          ),
          const SizedBox(height: UiConstants.sectionPadding),
          ResponsiveContent(child: const SectionHeader(title: 'Library')),
          ResponsiveContent(child: Card(child: _LibraryLinks())),
          const SizedBox(height: UiConstants.sectionPadding),
          ResponsiveContent(child: const SectionHeader(title: 'Storage')),
          ResponsiveContent(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _StorageCard(),
              ),
            ),
          ),
          const SizedBox(height: UiConstants.sectionPadding),
          ResponsiveContent(child: const SectionHeader(title: 'About')),
          const ResponsiveContent(child: Card(child: _AboutCard())),
          const SizedBox(height: UiConstants.spaceXxl),
        ],
      ),
    );
  }
}

class _IdentityCard extends ConsumerWidget {
  const _IdentityCard({required this.user});

  final UserEntity? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final isSignedIn = user != null;
    final avatarUrl = user?.avatarUrl;

    return Padding(
      padding: const EdgeInsets.only(top: UiConstants.pagePadding),
      child: Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(UiConstants.spaceLg),
          child: Column(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundImage: avatarUrl == null
                    ? null
                    : NetworkImage(avatarUrl),
                child: avatarUrl != null
                    ? null
                    : Icon(
                        Icons.person_rounded,
                        size: 36,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
              ),
              const SizedBox(height: UiConstants.spaceMd),
              Text(
                user?.username ?? 'Guest reader',
                style: AppTypography.display(
                  fontSize: 22,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: UiConstants.spaceXs),
              Text(
                isSignedIn
                    ? 'Your AO3 session is active on this device'
                    : 'Sign in to access works for registered readers.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (isSignedIn && (user!.works > 0 || user!.bookmarks > 0)) ...[
                const SizedBox(height: UiConstants.spaceLg),
                Wrap(
                  spacing: UiConstants.spaceSm,
                  runSpacing: UiConstants.spaceSm,
                  alignment: WrapAlignment.center,
                  children: [
                    StatPill(
                      icon: Icons.description_outlined,
                      value: TextUtils.formatNumber(user!.works),
                      label: 'Works',
                    ),
                    StatPill(
                      icon: Icons.bookmark_outline_rounded,
                      value: TextUtils.formatNumber(user!.bookmarks),
                      label: 'Bookmarks',
                    ),
                  ],
                ),
              ],
              if (user?.bio case final bio? when bio.trim().isNotEmpty) ...[
                const SizedBox(height: UiConstants.spaceLg),
                Text(
                  bio,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: UiConstants.spaceLg),
              SizedBox(
                width: double.infinity,
                child: isSignedIn
                    ? OutlinedButton.icon(
                        onPressed: () => _signOut(context, ref),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Sign out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                          minimumSize: const Size.fromHeight(
                            UiConstants.minTapTarget,
                          ),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: () => context.push('/login'),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Sign in'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            UiConstants.minTapTarget,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Sign out?',
      message: 'Your local library and reading history stay on this device.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(authStateProvider.notifier).logout();
    if (!context.mounted) return;
    context.showSnackBar('Signed out');
  }
}

class _LibraryLinks extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.favorite_border_rounded),
          title: const Text('Favorites'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/shelf/favorites'),
        ),
        ListTile(
          leading: const Icon(Icons.history_rounded),
          title: const Text('Reading history'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.go('/history'),
        ),
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: const Text('Downloads'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/downloads'),
        ),
      ],
    );
  }
}

class _StorageCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.read(databaseProvider).getStats();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: UiConstants.pagePadding,
          ),
          child: Row(
            children: [
              Expanded(
                child: StatBlock(
                  icon: Icons.menu_book_outlined,
                  value: '${stats['chapters'] ?? 0}',
                  label: 'Cached chapters',
                ),
              ),
              const SizedBox(width: UiConstants.spaceSm),
              Expanded(
                child: StatBlock(
                  icon: Icons.timelapse_rounded,
                  value: '${stats['readingHistory'] ?? 0}',
                  label: 'History entries',
                ),
              ),
            ],
          ),
        ),
        ListTile(
          leading: Icon(Icons.delete_sweep_outlined, color: AppColors.error),
          title: const Text('Clear local data'),
          subtitle: const Text('Removes cached chapters, history and library'),
          onTap: () => _confirmClear(context, ref),
        ),
      ],
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Clear local data?',
      message:
          'Cached works, chapters, reading history, bookmarks and downloads stored on '
          'this device will be removed. You can sign in again to restore your AO3 data.',
      confirmLabel: 'Delete everything',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(databaseProvider).clearAll();
    if (!context.mounted) return;

    // La caché se vació entera: cualquier provider que la tenga en memoria
    // seguiría mostrando datos que ya no existen, así que se invalidan todos.
    for (final provider in <ProviderOrFamily>[
      workDetailsProvider,
      chapterProvider,
      searchHistoryProvider,
      downloadsProvider,
      libraryItemsProvider,
      favoritesProvider,
      bookmarksProvider,
      libraryCountsProvider,
      readingHistoryProvider,
      continueReadingProvider,
      homeProvider,
    ]) {
      ref.invalidate(provider);
    }

    context.showSnackBar('Local data cleared');
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.info_outline_rounded),
          title: const Text('Version'),
          trailing: Text('1.0.0', style: theme.textTheme.bodyMedium),
        ),
        ListTile(
          leading: const Icon(Icons.public_rounded),
          title: const Text('Data source'),
          trailing: Text('AO3', style: theme.textTheme.bodyMedium),
        ),
      ],
    );
  }
}
