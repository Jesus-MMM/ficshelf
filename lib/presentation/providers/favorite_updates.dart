import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_provider.dart';
import 'download_provider.dart';
import 'library_provider.dart';
import 'settings_provider.dart';
import 'work_provider.dart';

final favoriteUpdatesProvider = Provider((ref) => FavoriteUpdates(ref));

class FavoriteUpdates {
  FavoriteUpdates(this.ref);
  final Ref ref;
  bool _checking = false;
  final _notifications = FlutterLocalNotificationsPlugin();

  Future<String?> check() async {
    final settings = ref.read(settingsProvider).valueOrNull;
    if (_checking ||
        settings == null ||
        !settings.notificationsEnabled ||
        !settings.notifyBookmarks) {
      return null;
    }
    _checking = true;
    try {
      final db = ref.read(databaseProvider);
      final remote = ref.read(ao3RemoteDataSourceProvider);
      final favorites = await ref.read(favoritesProvider.future);
      if (favorites.isEmpty) return null;
      final updates = <String>[];
      var failures = 0;
      for (final work in favorites) {
        final old = db.worksBox.get(work.id);
        if (old?.complete == true) continue;
        final key = 'checked:${work.id}';
        final last = db.local.get(key) as DateTime?;
        if (last != null && DateTime.now().difference(last).inMinutes < 15) {
          continue;
        }
        try {
          final fresh = await remote.fetchWork(work.id);
          if (fresh.nchapters < 1) throw StateError('No chapter count');
          await db.worksBox.put(work.id, fresh);
          await db.local.put(key, DateTime.now());
          ref.invalidate(workDetailsProvider(work.id));
          if (old != null && fresh.nchapters > old.nchapters) {
            updates.add(fresh.title ?? 'Work ${work.id}');
            if (settings.autoDownload) {
              ref.read(downloadRepositoryProvider).downloadWork(work.id);
            }
          }
        } catch (_) {
          failures++;
          if (failures >= 2) break;
        }
        if (work != favorites.last) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      if (updates.isEmpty) {
        return failures > 0 ? 'Some favorites could not be checked' : null;
      }
      final message = 'New chapters: ${updates.join(', ')}';
      if (Platform.isAndroid) {
        try {
          await _notifications.initialize(
            const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            ),
          );
          final granted = await _notifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
          if (granted == true) {
            await _notifications.show(
              1,
              'Favorite updates',
              message,
              const NotificationDetails(
                android: AndroidNotificationDetails(
                  'favorites',
                  'Favorite updates',
                  playSound: false,
                  visibility: NotificationVisibility.private,
                ),
              ),
            );
          }
        } catch (_) {
          // The library still displays the update if Android denies notifications.
        }
      }
      return message;
    } finally {
      _checking = false;
    }
  }
}
