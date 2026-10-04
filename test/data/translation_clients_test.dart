import 'dart:convert';
import 'dart:typed_data';

import 'package:ficshelf/core/errors/exceptions.dart';
import 'package:ficshelf/data/datasources/remote/translation/translation_client.dart';
import 'package:ficshelf/domain/entities/translation_entity.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// `Dio` que responde lo que se le pida sin tocar la red.
Dio fakeDio(
  ResponseBody Function(RequestOptions options) handler, {
  List<RequestOptions>? log,
}) {
  final dio = Dio();
  dio.httpClientAdapter = _StubAdapter(handler, log);
  return dio;
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler, this.log);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions>? log;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    log?.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(Object? data, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  group('TranslationClientRegistry', () {
    test('builds a client for every provider', () {
      for (final provider in TranslationProvider.values) {
        final client = TranslationClientRegistry.create(
          TranslationConfig(
            provider: provider,
            sourceLanguage: 'en',
            targetLanguage: 'es',
            apiKey: 'key',
          ),
        );

        expect(client.provider, provider);
      }
    });
  });

  group('GoogleTranslateClient', () {
    test('joins the sentences and reports the detected language', () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json([
          [
            ['Hola ', 'Hello '],
            ['mundo', 'world'],
            ['(', '('],
            ['original', 'original'],
            [')', ')'],
          ],
          null,
          'en',
        ]),
        log: sent,
      );

      final response = await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.google,
          sourceLanguage: 'auto',
          targetLanguage: 'es',
        ),
        http: dio,
      ).translate(text: 'Hello world (original)', sourceLanguage: 'auto', targetLanguage: 'es');

      expect(response.text, 'Hola mundo(original)');
      expect(response.detectedSource, 'en');
      expect(sent.single.queryParameters['client'], 'gtx');
      expect(sent.single.queryParameters['sl'], 'auto');
      expect(sent.single.queryParameters['q'], 'Hello world (original)');
    });

    test('reports an unreadable answer instead of returning nothing', () async {
      final dio = fakeDio((_) => json(<Object?>[]));

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.google,
            sourceLanguage: 'en',
            targetLanguage: 'es',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'en', targetLanguage: 'es'),
        throwsA(
          isA<ParsingException>().having(
            (error) => error.code,
            'code',
            'TRANSLATION_BAD_RESPONSE',
          ),
        ),
      );
    });
  });

  group('MyMemoryClient', () {
    test('sends the language pair and unescapes the answer', () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json({
          'responseData': {'translatedText': 'Hola &quot;mundo&quot;'},
          'responseStatus': 200,
        }),
        log: sent,
      );

      final response = await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.myMemory,
          sourceLanguage: 'en',
          targetLanguage: 'es',
        ),
        http: dio,
      ).translate(text: 'Hello world', sourceLanguage: 'en', targetLanguage: 'es');

      expect(response.text, 'Hola "mundo"');
      expect(sent.single.queryParameters['langpair'], 'en|es');
    });

    test('turns the daily quota into a readable error', () async {
      final dio = fakeDio(
        (_) => json({
          'responseStatus': 429,
          'responseDetails': 'MYMEMORY WARNING: USED MEMORY...',
        }),
      );

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.myMemory,
            sourceLanguage: 'en',
            targetLanguage: 'es',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'en', targetLanguage: 'es'),
        throwsA(
          isA<NetworkException>()
              .having((error) => error.code, 'code', 'TRANSLATION_QUOTA')
              .having((error) => error.message, 'message', contains('MYMEMORY')),
        ),
      );
    });

    test('cannot detect the source language', () {
      final client = TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.myMemory,
          sourceLanguage: 'en',
          targetLanguage: 'es',
        ),
      );

      expect(client.supportsAutoDetect, isFalse);
    });
  });

  group('LibreTranslateClient', () {
    test('posts to the configured server and only adds the key when given',
        () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json({
          'translatedText': 'Hola mundo',
          'detectedLanguage': {'language': 'en', 'confidence': 92},
        }),
        log: sent,
      );

      final response = await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.libreTranslate,
          sourceLanguage: 'auto',
          targetLanguage: 'es',
          libreEndpoint: 'https://libre.example/',
          apiKey: 'abc',
        ),
        http: dio,
      ).translate(text: 'Hello world', sourceLanguage: 'auto', targetLanguage: 'es');

      expect(response.text, 'Hola mundo');
      expect(response.detectedSource, 'en');
      expect(sent.single.uri.toString(), 'https://libre.example/translate');
      expect(sent.single.data['api_key'], 'abc');
      expect(sent.single.data['source'], 'auto');
      expect(sent.single.data['target'], 'es');
    });

    test('works without a key', () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json({'translatedText': 'Hola mundo'}),
        log: sent,
      );

      await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.libreTranslate,
          sourceLanguage: 'en',
          targetLanguage: 'es',
        ),
        http: dio,
      ).translate(text: 'Hello world', sourceLanguage: 'en', targetLanguage: 'es');

      expect((sent.single.data as Map).containsKey('api_key'), isFalse);
    });

    test('surfaces what the server complained about', () async {
      final dio = fakeDio(
        (_) => ResponseBody.fromString(
          jsonEncode({'error': 'Invalid API key'}),
          403,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.libreTranslate,
            sourceLanguage: 'en',
            targetLanguage: 'es',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'en', targetLanguage: 'es'),
        throwsA(
          isA<NetworkException>()
              .having((error) => error.message, 'message', contains('Invalid API key')),
        ),
      );
    });
  });

  group('DeepLClient', () {
    test('uses the free host and sends the key in a form', () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json({
          'translations': [
            {'detected_source_language': 'EN', 'text': 'Hola mundo'},
          ],
        }),
        log: sent,
      );

      final response = await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.deepl,
          sourceLanguage: 'en',
          targetLanguage: 'es',
          apiKey: 'deepl-key',
        ),
        http: dio,
      ).translate(text: 'Hello world', sourceLanguage: 'en', targetLanguage: 'es');

      expect(response.text, 'Hola mundo');
      expect(response.detectedSource, 'en');
      expect(sent.single.uri.host, 'api-free.deepl.com');
      expect(sent.single.data['auth_key'], 'deepl-key');
      expect(sent.single.data['source_lang'], 'EN');
      expect(sent.single.data['target_lang'], 'ES');
      expect(
        sent.single.contentType,
        Headers.formUrlEncodedContentType,
      );
    });

    test('uses the paid host when the free plan is off', () async {
      final sent = <RequestOptions>[];
      final dio = fakeDio(
        (_) => json({
          'translations': [
            {'text': 'Hola mundo'},
          ],
        }),
        log: sent,
      );

      await TranslationClientRegistry.create(
        const TranslationConfig(
          provider: TranslationProvider.deepl,
          sourceLanguage: 'pt',
          targetLanguage: 'es',
          apiKey: 'deepl-key',
          deeplFreeTier: false,
        ),
        http: dio,
      ).translate(text: 'Hello world', sourceLanguage: 'pt', targetLanguage: 'es');

      expect(sent.single.uri.host, 'api.deepl.com');
      expect(sent.single.data['source_lang'], 'PT-PT');
    });

    test('refuses to spend a request without a key', () async {
      var called = false;
      final dio = fakeDio((_) {
        called = true;
        return json(<Object?>[]);
      });

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.deepl,
            sourceLanguage: 'en',
            targetLanguage: 'es',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'en', targetLanguage: 'es'),
        throwsA(
          isA<AppException>()
              .having((error) => error.code, 'code', 'TRANSLATION_NOT_CONFIGURED'),
        ),
      );
      expect(called, isFalse);
    });

    test('refuses to guess the source language', () async {
      var called = false;
      final dio = fakeDio((_) {
        called = true;
        return json(<Object?>[]);
      });

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.deepl,
            sourceLanguage: 'auto',
            targetLanguage: 'es',
            apiKey: 'deepl-key',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'auto', targetLanguage: 'es'),
        throwsA(
          isA<AppException>()
              .having((error) => error.code, 'code', 'TRANSLATION_SOURCE_REQUIRED'),
        ),
      );
      expect(called, isFalse);
    });

    test('keeps the server message when it rejects the key', () async {
      final dio = fakeDio(
        (_) => ResponseBody.fromString(
          jsonEncode({'message': 'Unauthorized'}),
          403,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      expect(
        () => TranslationClientRegistry.create(
          const TranslationConfig(
            provider: TranslationProvider.deepl,
            sourceLanguage: 'en',
            targetLanguage: 'es',
            apiKey: 'bad',
          ),
          http: dio,
        ).translate(text: 'Hello', sourceLanguage: 'en', targetLanguage: 'es'),
        throwsA(
          isA<NetworkException>()
              .having((error) => error.code, 'code', 'TRANSLATION_KEY_REJECTED')
              .having((error) => error.message, 'message', contains('Unauthorized')),
        ),
      );
    });
  });
}