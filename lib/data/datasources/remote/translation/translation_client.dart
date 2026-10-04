import 'dart:async';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../domain/entities/translation_entity.dart';
import 'deepl_translate_client.dart';
import 'google_translate_client.dart';
import 'libre_translate_client.dart';
import 'mymemory_translate_client.dart';

/// Lo que un proveedor devuelve de una petición.
class TranslationResponse {
  const TranslationResponse({required this.text, this.detectedSource});

  final String text;

  /// Idioma que el proveedor dedujo, cuando lo dice. `null` si el origen se
  /// pidió explícitamente o si el proveedor no lo informa.
  final String? detectedSource;
}

/// Un proveedor de traducción, visto desde la app.
///
/// Cada implementación sabe su propio protocolo (endpoint, autenticación,
/// formato de la respuesta) y nada más: quién decide qué se traduce y cómo se
/// reconstruye el HTML es trabajo del datasource.
abstract class TranslationClient {
  TranslationClient({Dio? http}) : http = http ?? _defaultHttp();

  final Dio http;

  static Dio _defaultHttp() => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
          responseType: ResponseType.json,
          headers: const {'Accept': 'application/json'},
        ),
      );

  TranslationProvider get provider;

  /// Presupuesto de bytes UTF-8 por petición.
  int get maxRequestBytes;

  /// Si el proveedor deduce el idioma de origen por sí mismo.
  bool get supportsAutoDetect;

  /// Traduce un fragmento que ya cabe en [maxRequestBytes].
  Future<TranslationResponse> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });

  /// Código de origen en la convención del proveedor.
  String sourceCode(String language) => language.toLowerCase();

  /// Código de destino en la convención del proveedor.
  String targetCode(String language) => language.toLowerCase();

  /// Ejecuta la petición aplicando el timeout a nivel Dart.
  ///
  /// Verificado en dispositivo que una petición puede quedar colgada sin que
  /// disparen los timeouts de Dio, así que la garantía se pone aquí y no se
  /// delega en el cliente HTTP.
  Future<Response<dynamic>> send(Future<Response<dynamic>> Function() request) =>
      request().timeout(const Duration(seconds: 25));

  /// Traduce un fallo de red a algo que se pueda enseñar.
  AppException translateError(Object error, String providerLabel) {
    if (error is AppException) return error;
    if (error is TimeoutException) {
      return NetworkException(
        '$providerLabel did not answer in time',
        code: 'TRANSLATION_TIMEOUT',
      );
    }
    if (error is DioException) {
      final status = error.response?.statusCode;
      return NetworkException(
        status == null
            ? 'Could not reach $providerLabel'
            : '$providerLabel answered with an error ($status)',
        code: 'TRANSLATION_ERROR',
      );
    }
    return NetworkException(
      '$providerLabel failed: $error',
      code: 'TRANSLATION_ERROR',
    );
  }
}

/// Construye el cliente que corresponde a una configuración.
class TranslationClientRegistry {
  TranslationClientRegistry._();

  static TranslationClient create(TranslationConfig config, {Dio? http}) =>
      switch (config.provider) {
        TranslationProvider.google => GoogleTranslateClient(http: http),
        TranslationProvider.myMemory => MyMemoryClient(http: http),
        TranslationProvider.libreTranslate => LibreTranslateClient(
            endpoint: config.libreEndpoint,
            apiKey: config.apiKey,
            http: http,
          ),
        TranslationProvider.deepl => DeepLClient(
            apiKey: config.apiKey,
            freeTier: config.deeplFreeTier,
            http: http,
          ),
      };
}

/// Traduce entidades HTML que MyMemory devuelve escapadas en el JSON.
String unescapeEntities(String input) => input
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&apos;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&');
