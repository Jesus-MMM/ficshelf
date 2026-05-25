import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/colors.dart';
import '../../providers/library_provider.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
//    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _LibraryCard(
            icon: Icons.favorite,
            title: 'Favorites',
            color: AppColors.secondary,
            onTap: () => _showShelf(context, 'Favorites', 'favorites'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.bookmark,
            title: 'Bookmarks',
            color: AppColors.primary,
            onTap: () => _showShelf(context, 'Bookmarks', null),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.playlist_add_check,
            title: 'Reading List',
            color: AppColors.tertiary,
            onTap: () => _showShelf(context, 'Reading List', 'readingList'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.menu_book,
            title: 'Currently Reading',
            color: AppColors.info,
            onTap: () => _showShelf(context, 'Currently Reading', 'reading'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.check_circle,
            title: 'Completed',
            color: AppColors.success,
            onTap: () => _showShelf(context, 'Completed', 'completed'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.access_time,
            title: 'Want to Read',
            color: AppColors.warning,
            onTap: () => _showShelf(context, 'Want to Read', 'wantToRead'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.pause_circle,
            title: 'On Hold',
            color: Colors.orange,
            onTap: () => _showShelf(context, 'On Hold', 'onHold'),
          ),
          const SizedBox(height: 12),
          _LibraryCard(
            icon: Icons.cancel,
            title: 'Dropped',
            color: Colors.grey,
            onTap: () => _showShelf(context, 'Dropped', 'dropped'),
          ),
        ],
      ),
    );
  }

  void _showShelf(BuildContext context, String title, String? shelf) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ShelfPage(title: title, shelf: shelf),
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _LibraryCard({required this.icon, required this.title, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _ShelfPage extends ConsumerWidget {
  final String title;
  final String? shelf;

  const _ShelfPage({required this.title, required this.shelf});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(libraryItemsProvider(shelf));
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) {
          if (items.isEmpty) {
            return Center(child: Text('No items in $title'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final item = items[i];
              return Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  title: Text(item.workTitle ?? 'Unknown', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(item.author ?? 'Unknown'),
                  trailing: PopupMenuButton(
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'remove', child: Text('Remove')),
                    ],
                    onSelected: (v) {
                      if (v == 'remove') {
                        ref.read(libraryRepositoryProvider).removeFromLibrary(item.id);
                        ref.invalidate(libraryItemsProvider(shelf));
                      }
                    },
                  ),
                  onTap: () => context.push('/work/${item.workId}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
