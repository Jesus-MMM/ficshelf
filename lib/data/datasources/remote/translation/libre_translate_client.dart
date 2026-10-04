import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../domain/entities/translation_entity.dart';
import 'translation_client.dart';

/// LibreTranslate: instancias propias o públicas.
///
/// La clave es opcional porque depende del servidor: los oficiales la piden y
/// cualquiera autoalojado normalmente no. Por eso la interfaz no la exige para
/// este proveedor, sólo la ofrece.
class LibreTranslateClient extends TranslationClient {
  LibreTranslateClient({
    required String endpoint,
    this.apiKey,
    super.http,
  }) : endpoint = _normalize(endpoint);

  final String endpoint;
  final String? apiKey;

  static String _normalize(String raw) {
    final trimmed = raw.trim();
    final withoutTrailingSlash =
        trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed;
    return withoutTrailingSlash.isEmpty ? TranslationConfig.defaultLibreEndpoint : withoutTrailingSlash;
  }

  /// El endpoint acepta fragmentos largos, pero acortarlos mantiene las
  /// respuestas rápidas cuando el servidor tiene cola: 1800 bytes por petición.
  @override
  int get maxRequestBytes => 1800;

  @override
  bool get supportsAutoDetect => true;

  @override
  TranslationProvider get provider => TranslationProvider.libreTranslate;

  @override
  Future<TranslationResponse> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final payload = <String, dynamic>{
      'q': text,
      'source': sourceCode(sourceLanguage),
      'target': targetCode(targetLanguage),
      'format': 'text',
    };
    final key = apiKey?.trim();
    if (key != null && key.isNotEmpty) payload['api_key'] = key;

    final Response<dynamic> response;
    try {
      response = await send(
        () => http.post<dynamic>('$endpoint/translate', data: payload),
      );
    } on DioException catch (error) {
      throw _serverError(error);
    } catch (error) {
      throw translateError(error, provider.label);
    }

    return _parse(response.data);
  }

  /// Los servidores de LibreTranslate responden con 4xx/5xx y un cuerpo JSON
  /// `{"error": "..."}`, que es la única forma de saber si la clave falta, es
  /// incorrecta o el servidor está saturado.
  AppException _serverError(DioException error) {
    final data = error.response?.data;
    final message = data is Map ? data['error'] : null;
    if (message is String && message.trim().isNotEmpty) {
      return NetworkException(
        'LibreTranslate: ${message.trim()}',
        code: 'TRANSLATION_ERROR',
      );
    }
    return translateError(error, provider.label);
  }

  TranslationResponse _parse(dynamic data) {
    if (data is! Map) {
      throw ParsingException(
        'LibreTranslate answered in an unexpected format',
        code: 'TRANSLATION_BAD_RESPONSE',
      );
    }
    final error = data['error'];
    if (error is String && error.trim().isNotEmpty) {
      throw NetworkException(
        'LibreTranslate: ${error.trim()}',
        code: 'TRANSLATION_ERROR',
      );
    }
    final translated = data['translatedText'];
    if (translated is! String || translated.trim().isEmpty) {
      throw ParsingException(
        'LibreTranslate returned an empty translation',
        code: 'TRANSLATION_EMPTY',
      );
    }
    final detected = data['detectedLanguage'];
    final detectedCode = detected is Map ? detected['language'] : null;
    return TranslationResponse(
      text: translated,
      detectedSource: detectedCode is String && detectedCode.isNotEmpty ? detectedCode : null,
    );
  }
}
