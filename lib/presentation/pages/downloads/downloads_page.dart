import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/colors.dart';
import '../../../domain/entities/download_entity.dart';
import '../../providers/download_provider.dart';
// import '../../providers/auth_provider.dart';

class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadsAsync = ref.watch(downloadsProvider);
    // final isAuth = ref.watch(isAuthenticatedProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: () => ref.read(downloadRepositoryProvider).clearCompleted(),
          ),
        ],
      ),
      body: downloadsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (downloads) {
          if (downloads.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.download_outlined, size: 64, color: colorScheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No downloads yet', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('Download works to read offline'),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: downloads.length,
            itemBuilder: (_, i) {
              final d = downloads[i];
              return Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _statusColor(d.status).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_statusIcon(d.status), color: _statusColor(d.status)),
                  ),
                  title: Text(d.workTitle ?? 'Work ${d.workId}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: d.status == DownloadStatusEntity.completed
                      ? Text('${d.downloadedChapters}/${d.totalChapters} chapters')
                      : LinearProgressIndicator(value: d.progress),
                  trailing: d.status == DownloadStatusEntity.completed
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => ref.read(downloadRepositoryProvider).deleteDownload(d.id),
                        )
                      : null,
                  onTap: d.status == DownloadStatusEntity.completed
                      ? () => context.push('/work/${d.workId}')
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }

  IconData _statusIcon(DownloadStatusEntity status) {
    switch (status) {
      case DownloadStatusEntity.pending: return Icons.hourglass_empty;
      case DownloadStatusEntity.downloading: return Icons.downloading;
      case DownloadStatusEntity.completed: return Icons.check_circle;
      case DownloadStatusEntity.failed: return Icons.error;
      case DownloadStatusEntity.paused: return Icons.pause;
    }
  }

  Color _statusColor(DownloadStatusEntity status) {
    switch (status) {
      case DownloadStatusEntity.pending: return AppColors.warning;
      case DownloadStatusEntity.downloading: return AppColors.info;
      case DownloadStatusEntity.completed: return AppColors.success;
      case DownloadStatusEntity.failed: return AppColors.error;
      case DownloadStatusEntity.paused: return Colors.orange;
    }
  }
}
