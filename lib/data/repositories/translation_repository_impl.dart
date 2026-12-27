import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../database/app_database.dart';
import 'dart:collection';

import '../../core/errors/exceptions.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/translation_entity.dart';
import '../../domain/repositories/translation_repository.dart';
import '../datasources/remote/translation_remote_datasource.dart';

class TranslationRepositoryImpl implements TranslationRepository {
  TranslationRepositoryImpl({required this.remoteDataSource, this.database});
  final AppDatabase? database;
  final TranslationRemoteDataSource remoteDataSource;

  /// Capítulos traducidos que se recuerdan. Suficiente para el historial
  /// inmediato de lectura sin crecer sin límite en una sesión larga.
  static const int _maxCachedChapters = 12;

  final LinkedHashMap<String, TranslatedChapter> _cache = LinkedHashMap();

  @override
  Future<Result<TranslatedChapter>> translateChapter({
    required int chapterNumber,
    bool refresh = false,
    required String html,
    required TranslationConfig config,
  }) async {
    // El contenido entra en la clave: si el capítulo se vuelve a descargar con
    // texto distinto (AO3 lo edita), no se sirve la traducción anterior.
    final key =
        'tr:${sha256.convert(utf8.encode('${config.identity}|${config.libreEndpoint}|$chapterNumber|$html'))}';
    final cached = _cache.remove(key);
    if (cached != null && !refresh) {
      _cache[key] = cached;
      return Success(cached);
    }

    try {
      final db = database;
      final stored = refresh ? null : await db?.translations.get(key);
      if (stored != null) {
        final chapter = TranslatedChapter(
          chapterNumber: chapterNumber,
          html: stored['html'] as String,
          sourceLanguage: stored['source'] as String,
          targetLanguage: config.targetLanguage,
          provider: config.provider,
        );
        _remember(key, chapter);
        return Success(chapter);
      }
      final translated = await remoteDataSource.translateChapter(
        chapterNumber: chapterNumber,
        html: html,
        config: config,
      );
      if (db != null) {
        await db.translations.put(key, {
          'html': translated.html,
          'source': translated.sourceLanguage,
        });
        await db.recordSize(key, translated.html.length * 2);
      }
      _remember(key, translated);
      return Success(translated);
    } on AppException catch (error) {
      return Failure(AppFailure(error.message, code: error.code));
    } catch (error) {
      return Failure(AppFailure('Translation failed: $error'));
    }
  }

  @override
  Future<Result<String>> translateText({
    required String text,
    required TranslationConfig config,
  }) async {
    try {
      final translated = await remoteDataSource.translateText(
        text: text,
        config: config,
      );
      return Success(translated);
    } on AppException catch (error) {
      return Failure(AppFailure(error.message, code: error.code));
    } catch (error) {
      return Failure(AppFailure('Translation failed: $error'));
    }
  }

  @override
  void clearCache() => _cache.clear();

  void _remember(String key, TranslatedChapter translated) {
    _cache[key] = translated;
    while (_cache.length > _maxCachedChapters) {
      _cache.remove(_cache.keys.first);
    }
  }
}
