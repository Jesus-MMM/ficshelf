import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../domain/entities/translation_entity.dart';
import 'translation_client.dart';

/// MyMemory, el otro proveedor que funciona sin API key.
///
/// El precio es doble: 500 bytes por petición y una cuota diaria de palabras
/// (unas 5.000 sin correo). Sirve para traducir un capítulo suelto, no una obra
/// seguida, así que la interfaz avisa de ello en lugar de dejar que el usuario
/// descubra el corte a mitad del tercer capítulo.
class MyMemoryClient extends TranslationClient {
  MyMemoryClient({super.http});

  static const String _endpoint = 'https://api.mymemory.translated.net/get';

  /// Límite del endpoint sin correo registrado.
  static const int _requestLimit = 480;

  @override
  int get maxRequestBytes => _requestLimit;

  /// MyMemory exige el idioma de origen: no tiene autodetección.
  @override
  bool get supportsAutoDetect => false;

  @override
  TranslationProvider get provider => TranslationProvider.myMemory;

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
            'q': text,
            'langpair': '${sourceCode(sourceLanguage)}|${targetCode(targetLanguage)}',
            'mt': 1,
          },
        ),
      );
    } catch (error) {
      throw translateError(error, provider.label);
    }

    return _parse(response.data);
  }

  TranslationResponse _parse(dynamic data) {
    if (data is! Map) {
      throw ParsingException(
        'MyMemory answered in an unexpected format',
        code: 'TRANSLATION_BAD_RESPONSE',
      );
    }

    // La cuota agotada llega con status 429 y un detalle legible, que es más
    // útil que un "error de red" cuando lo que ha pasado es justo eso.
    final status = data['responseStatus'];
    if (status is int && status != 200) {
      final details = data['responseDetails'];
      throw NetworkException(
        details is String && details.isNotEmpty
            ? 'MyMemory: $details'
            : 'MyMemory answered with an error ($status)',
        code: status == 429 ? 'TRANSLATION_QUOTA' : 'TRANSLATION_ERROR',
      );
    }

    final responseData = data['responseData'];
    final raw = responseData is Map ? responseData['translatedText'] : null;
    if (raw is! String || raw.trim().isEmpty) {
      throw ParsingException(
        'MyMemory returned an empty translation',
        code: 'TRANSLATION_EMPTY',
      );
    }
    return TranslationResponse(text: unescapeEntities(raw));
  }
}
