import '../../domain/entities/translation_entity.dart';
import 'settings_provider.dart';
import 'translation_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/download_entity.dart';
import '../../domain/repositories/download_repository.dart';
import '../../data/repositories/download_repository_impl.dart';
import 'database_provider.dart';

final downloadRepositoryProvider = Provider<DownloadRepository>((ref) {
  final remote = ref.read(ao3RemoteDataSourceProvider);
  final db = ref.read(databaseProvider);
  return DownloadRepositoryImpl(
    remoteDataSource: remote,
    database: db,
    configFor: (language) async {
      final settings = ref.read(settingsProvider).requireValue;
      final key = settings.translationProvider.usesApiKey
          ? await ref.read(translationApiKeyProvider.future)
          : null;
      return TranslationConfig.fromSettings(
        settings.copyWith(translationTargetLanguage: language),
        apiKey: key,
      );
    },
  );
});

final downloadsProvider = FutureProvider<List<DownloadEntity>>((ref) async {
  final repo = ref.read(downloadRepositoryProvider);
  final changes = ref
      .read(databaseProvider)
      .downloadsBox
      .watch()
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  final result = await repo.getDownloads();
  return result.when((downloads) => downloads, (error) => throw error);
});

final offlineTranslationProvider = FutureProvider.autoDispose
    .family<TranslatedChapter?, ({int work, int chapter, String language})>((
      ref,
      params,
    ) async {
      final row = await ref
          .read(databaseProvider)
          .offlineChapter(params.work, params.language, params.chapter);
      if (row == null) return null;
      return TranslatedChapter(
        chapterNumber: params.chapter,
        html: row['html'] as String,
        sourceLanguage: row['source'] as String,
        targetLanguage: params.language,
        provider: TranslationProvider.parse(row['provider'] as String?),
      );
    });
