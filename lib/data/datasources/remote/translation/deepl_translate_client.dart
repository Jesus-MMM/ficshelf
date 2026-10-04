import 'package:dio/dio.dart';

import '../../../../core/constants/translation_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../domain/entities/translation_entity.dart';
import 'translation_client.dart';

/// DeepL: la mejor calidad de los cuatro, a cambio de una API key.
///
/// El plan gratuito y el de pago viven en hosts distintos y con límites
/// distintos, así que la elección se persiste en los ajustes.
class DeepLClient extends TranslationClient {
  DeepLClient({
    required this.apiKey,
    required this.freeTier,
    super.http,
  });

  final String? apiKey;
  final bool freeTier;

  static const String _freeHost = 'https://api-free.deepl.com';
  static const String _proHost = 'https://api.deepl.com';

  @override
  int get maxRequestBytes => 4500;

  /// DeepL exige `source_lang`, así que aquí no se puede pedir "auto".
  @override
  bool get supportsAutoDetect => false;

  @override
  TranslationProvider get provider => TranslationProvider.deepl;

  /// DeepL usa códigos en mayúsculas y distingue variantes de portugués y
  /// chino, que el catálogo ISO no trae.
  @override
  String sourceCode(String language) {
    final code = _deeplCode(language);
    if (code == null) {
      throw AppException(
        'DeepL needs to know the language of the chapter. Pick one in Translation settings.',
        code: 'TRANSLATION_SOURCE_REQUIRED',
      );
    }
    return code;
  }

  @override
  String targetCode(String language) {
    final code = _deeplCode(language);
    if (code == null) {
      throw AppException(
        'DeepL does not support ${language.toUpperCase()} as a target language',
        code: 'TRANSLATION_LANGUAGE_UNSUPPORTED',
      );
    }
    return code;
  }

  String? _deeplCode(String language) {
    if (language == kAutoLanguage) return null;
    for (final known in TranslationConstants.languages) {
      if (known.code == language) return known.deeplCode;
    }
    return null;
  }

  @override
  Future<TranslationResponse> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final key = apiKey?.trim();
    if (key == null || key.isEmpty) {
      throw AppException(
        'DeepL needs an API key. Add one in Settings.',
        code: 'TRANSLATION_NOT_CONFIGURED',
      );
    }

    // sourceCode/targetCode lanzan si el idioma no sirve, y eso debe pasar antes
    // de gastar la petición.
    final source = sourceCode(sourceLanguage);
    final target = targetCode(targetLanguage);

    final Response<dynamic> response;
    try {
      response = await send(
        () => http.post<dynamic>(
          '${freeTier ? _freeHost : _proHost}/v2/translate',
          // DeepL acepta sólo formularios classical; dio url-codifica el mapa
          // por su cuenta cuando el content-type no es JSON.
          data: <String, dynamic>{
            'auth_key': key,
            'text': text,
            'source_lang': source,
            'target_lang': target,
          },
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
          ),
        ),
      );
    } on DioException catch (error) {
      throw _apiError(error);
    } catch (error) {
      throw translateError(error, provider.label);
    }

    return _parse(response.data);
  }

  /// DeepL explica los 4xx en el cuerpo (`{"message": "..."}`), y la diferencia
  /// entre "clave inválida" y "cuota agotada" es justo lo que el usuario
  /// necesita para arreglarlo.
  AppException _apiError(DioException error) {
    final data = error.response?.data;
    final message = data is Map ? data['message'] : null;
    if (message is String && message.trim().isNotEmpty) {
      return NetworkException(
        'DeepL: ${message.trim()}',
        code: error.response?.statusCode == 403
            ? 'TRANSLATION_KEY_REJECTED'
            : 'TRANSLATION_ERROR',
      );
    }
    return translateError(error, provider.label);
  }

  TranslationResponse _parse(dynamic data) {
    if (data is! Map) {
      throw ParsingException(
        'DeepL answered in an unexpected format',
        code: 'TRANSLATION_BAD_RESPONSE',
      );
    }
    final translations = data['translations'];
    if (translations is! List || translations.isEmpty) {
      throw ParsingException(
        'DeepL returned an empty translation',
        code: 'TRANSLATION_EMPTY',
      );
    }
    final first = translations.first;
    if (first is! Map || first['text'] is! String) {
      throw ParsingException(
        'DeepL returned an empty translation',
        code: 'TRANSLATION_EMPTY',
      );
    }
    final detected = first['detected_source_language'];
    return TranslationResponse(
      text: first['text'] as String,
      detectedSource: detected is String && detected.isNotEmpty
          ? detected.toLowerCase()
          : null,
    );
  }
}
