import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../domain/entities/translation_entity.dart';
import 'translation_client.dart';

/// Google Translate mediante su endpoint público sin clave.
///
/// Es el que usa la app por defecto: no necesita configuración y aguanta
/// capítulos enteros. El endpoint `gtx` es el mismo que usa el navegador, así
/// que no es un API oficial con contrato estable; si algún día deja de
/// responder, el error se ve claro en el lector y se cambia de proveedor desde
/// Ajustes sin tocar código.
class GoogleTranslateClient extends TranslationClient {
  GoogleTranslateClient({super.http});

  static const String _endpoint = 'https://translate.googleapis.com/translate_a/single';

  /// Un capítulo de AO3 ronda los 20-30 KB de texto. El endpoint aguanta mucho
  /// más, pero por URL la petición se encoge a 3500 bytes para no acercarse al
  /// límite de longitud de request que imponen algunos intermediarios.
  @override
  int get maxRequestBytes => 3500;

  @override
  bool get supportsAutoDetect => true;

  @override
  TranslationProvider get provider => TranslationProvider.google;

  @override
  Future<TranslationResponse> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final Response<dynamic> response;
    try {
      response = await send(
        () => http.get<dynamic>(
          _endpoint,
          queryParameters: {
            'client': 'gtx',
            'sl': sourceCode(sourceLanguage),
            'tl': targetCode(targetLanguage),
            'dt': 't',
            'ie': 'UTF-8',
            'oe': 'UTF-8',
            'q': text,
          },
        ),
      );
    } catch (error) {
      throw translateError(error, provider.label);
    }

    return _parse(response.data);
  }

  TranslationResponse _parse(dynamic data) {
    if (data is! List || data.isEmpty) {
      throw ParsingException(
        'Google answered in an unexpected format',
        code: 'TRANSLATION_BAD_RESPONSE',
      );
    }
    // data[0] son las frases traducidas, data[2] el idioma detectado (sólo
    // cuando se pidió "auto").
    final sentences = data.first;
    final buffer = StringBuffer();
    if (sentences is List) {
      for (final sentence in sentences) {
        if (sentence is List && sentence.isNotEmpty && sentence.first is String) {
          buffer.write(sentence.first);
        }
      }
    }
    final translated = buffer.toString();
    if (translated.trim().isEmpty) {
      throw ParsingException(
        'Google returned an empty translation',
        code: 'TRANSLATION_EMPTY',
      );
    }
    final detected = data.length > 2 && data[2] is String && (data[2] as String).isNotEmpty
        ? data[2] as String
        : null;
    return TranslationResponse(text: translated, detectedSource: detected);
  }
}
