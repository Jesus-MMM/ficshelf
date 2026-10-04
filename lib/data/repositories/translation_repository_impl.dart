import 'dart:collection';

import '../../core/errors/exceptions.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/translation_entity.dart';
import '../../domain/repositories/translation_repository.dart';
import '../datasources/remote/translation_remote_datasource.dart';

/// Traducción de capítulos con caché en memoria.
///
/// Un capítulo traducido se guarda mientras se lee la obra y se reutiliza al
/// volver atrás o al cambiar de capítulo. No se persiste en disco a propósito:
/// el resultado depende del proveedor y de su versión del modelo, y una
/// traducción vieja cacheada durante semanas engaña más que ayuda. El coste es
/// bajo porque bajar el capítulo otra vez también lo es.
class TranslationRepositoryImpl implements TranslationRepository {
  TranslationRepositoryImpl({required this.remoteDataSource});

  final TranslationRemoteDataSource remoteDataSource;

  /// Capítulos traducidos que se recuerdan. Suficiente para el historial
  /// inmediato de lectura sin crecer sin límite en una sesión larga.
  static const int _maxCachedChapters = 12;

  final LinkedHashMap<String, TranslatedChapter> _cache = LinkedHashMap();

  @override
  Future<Result<TranslatedChapter>> translateChapter({
    required int chapterNumber,
    required String html,
    required TranslationConfig config,
  }) async {
    // El contenido entra en la clave: si el capítulo se vuelve a descargar con
    // texto distinto (AO3 lo edita), no se sirve la traducción anterior.
    final key = '${config.identity}|ch$chapterNumber|${html.hashCode}';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return Success(cached);
    }

    try {
      final translated = await remoteDataSource.translateChapter(
        chapterNumber: chapterNumber,
        html: html,
        config: config,
      );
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
