import 'dart:convert';
import 'dart:typed_data';

import 'package:ficshelf/core/errors/exceptions.dart';
import 'package:ficshelf/data/datasources/remote/translation_remote_datasource.dart';
import 'package:ficshelf/domain/entities/translation_entity.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sustituciones del falso traductor, suficientes para distinguir lo traducido
/// de lo que se quedó en inglés.
const _dictionary = {
  'Hello': 'Hola',
  'world': 'mundo',
  'Páragraph': 'Párrafo',
  'number': 'número',
  'texto': 'texto',
};

String _translate(String text) {
  var result = text;
  _dictionary.forEach((from, to) => result = result.replaceAll(from, to));
  return result;
}

/// Respuesta del endpoint `gtx` de Google, respetando la numeración de los lotes.
Object googleAnswer(String payload, {String detected = 'en'}) {
  final lines = payload.split('\n').map((line) {
    final marker = RegExp(r'^(\s*\[\d+\]\s*)(.*)$').firstMatch(line);
    return marker == null
        ? _translate(line)
        : '${marker.group(1)}${_translate(marker.group(2)!.trim())}';
  }).toList();
  return [
    [
      [lines.join('\n'), payload],
    ],
    null,
    detected,
  ];
}

/// `Dio` que contesta como el endpoint `gtx`, sin tocar la red.
Dio fakeGoogle({
  List<RequestOptions>? log,
  String detected = 'en',
  int? failStatusAt,
}) {
  final dio = Dio();
  var calls = 0;
  dio.httpClientAdapter = _StubAdapter((options) {
    calls++;
    if (failStatusAt != null && calls == failStatusAt) {
      return ResponseBody.fromString('upstream is sad', failStatusAt);
    }
    return ResponseBody.fromString(
      jsonEncode(
        googleAnswer(
          options.queryParameters['q'] as String? ?? '',
          detected: detected,
        ),
      ),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }, log);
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

void main() {
  const google = TranslationConfig(
    provider: TranslationProvider.google,
    sourceLanguage: 'auto',
    targetLanguage: 'es',
  );

  group('TranslationRemoteDataSource.translateChapter', () {
    test('offline download splits a damaged batch and preserves node order', () async {
      final sent = <RequestOptions>[];
      final http = Dio();
      http.httpClientAdapter = _StubAdapter((request) {
        final payload = request.queryParameters['q'] as String;
        return ResponseBody.fromString(
          jsonEncode(googleAnswer(payload.startsWith('[1]') ? '[1] Hello' : payload)),
          200,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
        );
      }, sent);
      var checks = 0;
      final source = TranslationRemoteDataSource(
        http: http,
        beforeBatch: () async { checks++; },
      );
      final result = await source.translateChapter(
        chapterNumber: 1,
        html: '<p>Hello <em>world</em></p>',
        config: google,
      );
      expect(result.html, '<p>Hola <em>mundo</em></p>');
      expect(checks, 3);
      expect(sent, hasLength(3));
    });

    test('translates the text of every node and keeps the markup', () async {
      final sent = <RequestOptions>[];
      final dataSource = TranslationRemoteDataSource(http: fakeGoogle(log: sent));

      final chapter = await dataSource.translateChapter(
        chapterNumber: 1,
        html: '<p>Hello <em>world</em></p>',
        config: google,
      );

      expect(chapter.html, '<p>Hola <em>mundo</em></p>');
      expect(chapter.sourceLanguage, 'en');
      expect(chapter.targetLanguage, 'es');
      expect(chapter.provider, TranslationProvider.google);
      expect(
        sent.single.queryParameters['q'],
        '[1] Hello \n[2] world',
        reason: 'one request per batch, numbered only when it carries several pieces',
      );
    });

    test('does not touch the network when there is no text', () async {
      final sent = <RequestOptions>[];
      final dataSource = TranslationRemoteDataSource(http: fakeGoogle(log: sent));

      final chapter = await dataSource.translateChapter(
        chapterNumber: 1,
        html: '<img src="https://example.com/a.png"/>',
        config: google,
      );

      expect(sent, isEmpty);
      expect(chapter.html, '<img src="https://example.com/a.png"/>');
    });

    test('splits a long chapter into several requests', () async {
      final sent = <RequestOptions>[];
      final dataSource = TranslationRemoteDataSource(http: fakeGoogle(log: sent));

      final chapter = await dataSource.translateChapter(
        chapterNumber: 2,
        html: List.generate(400, (i) => '<p>Páragraph number $i.</p>').join(),
        config: google,
      );

      expect(sent.length, greaterThan(1));
      expect(chapter.html, contains('<p>Párrafo número 0.</p>'));
      expect(chapter.html, isNot(contains('Páragraph')));
      expect(chapter.html, endsWith('</p>'));
    });

    test('keeps the original text of the batches that fail', () async {
      final dataSource = TranslationRemoteDataSource(
        http: fakeGoogle(failStatusAt: 1),
      );

      final chapter = await dataSource.translateChapter(
        chapterNumber: 1,
        html: List.generate(400, (i) => '<p>Páragraph number $i.</p>').join(),
        config: google,
      );

      expect(chapter.html, contains('Párrafo número'),
          reason: 'the batches that worked are still translated');
      expect(chapter.html, contains('Páragraph number'),
          reason: 'the batch that failed keeps its original text');
    });

    test('says so when the chapter is already in the target language', () async {
      final dataSource = TranslationRemoteDataSource(
        http: fakeGoogle(detected: 'es'),
      );

      final chapter = await dataSource.translateChapter(
        chapterNumber: 1,
        html: '<p>Hello world</p>',
        config: google,
      );

      expect(chapter.isAlreadyInTarget, isTrue);
      expect(chapter.html, '<p>Hello world</p>');
    });

    test('refuses to spend a request on a provider without a key', () async {
      final sent = <RequestOptions>[];
      final dataSource = TranslationRemoteDataSource(http: fakeGoogle(log: sent));

      await expectLater(
        dataSource.translateChapter(
          chapterNumber: 1,
          html: '<p>Hello world</p>',
          config: const TranslationConfig(
            provider: TranslationProvider.deepl,
            sourceLanguage: 'en',
            targetLanguage: 'es',
          ),
        ),
        throwsA(isA<AppException>().having(
          (error) => error.code,
          'code',
          'TRANSLATION_NOT_CONFIGURED',
        )),
      );
      expect(sent, isEmpty);
    });

    test('refuses to guess the language for providers that cannot', () async {
      await expectLater(
        TranslationRemoteDataSource(http: fakeGoogle()).translateChapter(
          chapterNumber: 1,
          html: '<p>Hello world</p>',
          config: const TranslationConfig(
            provider: TranslationProvider.myMemory,
            sourceLanguage: 'auto',
            targetLanguage: 'es',
          ),
        ),
        throwsA(isA<AppException>().having(
          (error) => error.code,
          'code',
          'TRANSLATION_SOURCE_REQUIRED',
        )),
      );
    });
  });

  group('TranslationRemoteDataSource.translateText', () {
    test('returns the answer without touching the markup', () async {
      final dataSource = TranslationRemoteDataSource(http: fakeGoogle());

      final text = await dataSource.translateText(
        text: 'Hello world',
        config: google,
      );

      expect(text, 'Hola mundo');
    });

    test('short-circuits an empty string', () async {
      final sent = <RequestOptions>[];

      final text = await TranslationRemoteDataSource(
        http: fakeGoogle(log: sent),
      ).translateText(text: '   ', config: google);

      expect(text, isEmpty);
      expect(sent, isEmpty);
    });
  });
}
