import 'package:dio/dio.dart';

import '../../../core/errors/exceptions.dart';
import '../../../core/utils/translatable_html.dart';
import '../../../core/utils/trace.dart';
import '../../../domain/entities/translation_entity.dart';
import 'translation/translation_client.dart';

/// Traduce capítulos con el proveedor externo que elija el usuario.
///
/// El datasource es quien decide **qué** se traduce y **cómo se reconstruye** el
/// capítulo; el proveedor (ver `TranslationClient`) sólo sabe hablar su
/// protocolo. Así, añadir un proveedor nuevo no toca nada del HTML ni del
/// troceado.
///
/// Falla lanzando [AppException], como el resto de datasources: envolverlo en
/// `Result` es trabajo del repositorio.
class TranslationRemoteDataSource {
  TranslationRemoteDataSource({this.http, this.beforeBatch});
  // Downloads require a complete response and recheck pause/Wi-Fi per batch.
  final Future<void> Function()? beforeBatch;

  /// Cliente HTTP que se pasa a los proveedores. `null` para que cada uno cree
  /// el suyo; se inyecta en las pruebas.
  final Dio? http;

  Future<TranslatedChapter> translateChapter({
    required int chapterNumber,
    required String html,
    required TranslationConfig config,
  }) async {
    if (html.trim().isEmpty) return _unchanged(chapterNumber, html, config);

    if (!config.isConfigured) {
      throw AppException(
        '${config.provider.label} needs an API key. Add one in Settings.',
        code: 'TRANSLATION_NOT_CONFIGURED',
      );
    }

    final client = TranslationClientRegistry.create(config, http: http);
    if (config.sourceLanguage == kAutoLanguage && !client.supportsAutoDetect) {
      throw AppException(
        '${config.provider.label} cannot detect the chapter language. '
        'Pick one in Translation settings.',
        code: 'TRANSLATION_SOURCE_REQUIRED',
      );
    }

    final document = TranslatableHtml(html);
    final batches = document.plan(maxBytes: client.maxRequestBytes);
    if (batches.isEmpty) {
      // Capítulo sin texto traducible (sólo imágenes o separadores): devolverlo
      // tal cual es mejor que gastar una petición en nada.
      return _unchanged(chapterNumber, html, config);
    }

    var detectedSource = config.isSourceKnown ? config.sourceLanguage : null;
    final translated = <String>[];

    for (final batch in batches) {
      try {
        await beforeBatch?.call();
        final response = await client.translate(
          text: batch.payload,
          sourceLanguage: config.sourceLanguage,
          targetLanguage: config.targetLanguage,
        );
        Dbg.log(
          'TRACE tr: ${batch.items.length} piece(s) '
          '${config.sourceLanguage}->${config.targetLanguage} -> '
          '${response.text.length} chars',
        );
        detectedSource ??= response.detectedSource;
        translated.addAll(
          batch.read(response.text, strict: beforeBatch != null),
        );
      } catch (error) {
        if (beforeBatch != null) rethrow;
        // Un lote que falla no tira el capítulo: se conserva su texto original
        // y se sigue con el resto, que es lo que hace tolerable traducir sin
        // red fiable.
        Dbg.log('TRACE tr: batch failed ($error), keeping the original text');
        translated.addAll([for (final item in batch.items) item.text]);
      }
    }

    final resolvedSource = detectedSource ?? config.sourceLanguage;
    // El capítulo ya estaba en el idioma pedido: se devuelve sin cambios y el
    // lector lo dice, en vez de pintar una "traducción" que no lo es.
    if (resolvedSource == config.targetLanguage) {
      return _unchanged(chapterNumber, html, config, source: resolvedSource);
    }

    document.apply(translated);
    return TranslatedChapter(
      chapterNumber: chapterNumber,
      html: document.html,
      sourceLanguage: resolvedSource,
      targetLanguage: config.targetLanguage,
      provider: config.provider,
    );
  }

  /// Traduce un fragmento suelto, sin reconstrucción de HTML.
  Future<String> translateText({
    required String text,
    required TranslationConfig config,
  }) async {
    if (text.trim().isEmpty) return '';
    if (!config.isConfigured) {
      throw AppException(
        '${config.provider.label} needs an API key. Add one in Settings.',
        code: 'TRANSLATION_NOT_CONFIGURED',
      );
    }

    final client = TranslationClientRegistry.create(config, http: http);
    if (config.sourceLanguage == kAutoLanguage && !client.supportsAutoDetect) {
      throw AppException(
        '${config.provider.label} cannot detect the chapter language.',
        code: 'TRANSLATION_SOURCE_REQUIRED',
      );
    }

    final response = await client.translate(
      text: text,
      sourceLanguage: config.sourceLanguage,
      targetLanguage: config.targetLanguage,
    );
    return response.text;
  }

  TranslatedChapter _unchanged(
    int chapterNumber,
    String html,
    TranslationConfig config, {
    String? source,
  }) => TranslatedChapter(
    chapterNumber: chapterNumber,
    html: html,
    sourceLanguage: source ?? config.targetLanguage,
    targetLanguage: config.targetLanguage,
    provider: config.provider,
  );
}
