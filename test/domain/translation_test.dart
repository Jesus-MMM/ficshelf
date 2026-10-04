import 'package:ficshelf/core/constants/translation_constants.dart';
import 'package:ficshelf/domain/entities/settings_entity.dart';
import 'package:ficshelf/domain/entities/translation_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TranslationProvider', () {
    test('reads back what was persisted', () {
      for (final provider in TranslationProvider.values) {
        expect(TranslationProvider.parse(provider.name), provider);
      }
    });

    test('falls back to the keyless default on garbage', () {
      expect(TranslationProvider.parse('deepl-labs'), TranslationProvider.google);
      expect(TranslationProvider.parse(null), TranslationProvider.google);
    });

    test('only lists providers that work out of the box', () {
      expect(TranslationProvider.keyless, [
        TranslationProvider.google,
        TranslationProvider.myMemory,
        TranslationProvider.libreTranslate,
      ]);
      expect(TranslationProvider.deepl.requiresApiKey, isTrue);
    });

    test('knows which providers accept an optional key', () {
      expect(TranslationProvider.deepl.usesApiKey, isTrue);
      expect(TranslationProvider.libreTranslate.usesApiKey, isTrue);
      expect(TranslationProvider.google.usesApiKey, isFalse);
      expect(TranslationProvider.myMemory.usesApiKey, isFalse);
    });
  });

  group('TranslationConfig', () {
    const keyless = TranslationConfig(
      provider: TranslationProvider.google,
      sourceLanguage: kAutoLanguage,
      targetLanguage: 'es',
    );

    test('is configured without a key when the provider does not need one', () {
      expect(keyless.isConfigured, isTrue);
    });

    test('is not configured without a key when the provider demands one', () {
      const deepl = TranslationConfig(
        provider: TranslationProvider.deepl,
        sourceLanguage: 'en',
        targetLanguage: 'es',
      );

      expect(deepl.isConfigured, isFalse);
      expect(deepl.copyWith(apiKey: '  ').isConfigured, isFalse);
      expect(deepl.copyWith(apiKey: 'key').isConfigured, isTrue);
    });

    test('needs translation only when the languages differ', () {
      expect(keyless.needsTranslation, isTrue);
      expect(keyless.copyWith(sourceLanguage: 'es').needsTranslation, isFalse);
    });

    test('changes identity when something that affects the result changes', () {
      expect(keyless.copyWith(targetLanguage: 'fr').identity,
          isNot(keyless.identity));
      expect(keyless.copyWith(sourceLanguage: 'en').identity,
          isNot(keyless.identity));
      expect(keyless.copyWith(deeplFreeTier: false).identity,
          isNot(keyless.identity));

      // Cambiar el servidor de LibreTranslate o la clave no cambia el texto
      // traducido, así que no invalida nada.
      expect(keyless.copyWith(libreEndpoint: 'https://otro.example').identity,
          keyless.identity);
      expect(keyless.copyWith(apiKey: 'otra-clave').identity, keyless.identity);
    });

    test('is built from the persisted settings', () {
      const settings = SettingsEntity(
        translationProvider: TranslationProvider.myMemory,
        translationSourceLanguage: 'en',
        translationTargetLanguage: 'fr',
        translationLibreEndpoint: 'https://libre.example',
        translationDeeplFreeTier: false,
      );
      final config = TranslationConfig.fromSettings(settings, apiKey: 'k');

      expect(config.provider, TranslationProvider.myMemory);
      expect(config.sourceLanguage, 'en');
      expect(config.targetLanguage, 'fr');
      expect(config.libreEndpoint, 'https://libre.example');
      expect(config.deeplFreeTier, isFalse);
      expect(config.apiKey, 'k');
    });
  });

  group('TranslationConstants', () {
    test('describes every catalogued language', () {
      for (final language in TranslationConstants.languages) {
        expect(TranslationConstants.labelOf(language.code), language.label);
        expect(TranslationConstants.shortLabelOf(language.code), isNotEmpty);
      }
    });

    test('recognises the pseudo-language used for detection', () {
      expect(TranslationConstants.labelOf(kAutoLanguage), isNotEmpty);
    });

    test('falls back to the raw code for a language off the catalog', () {
      expect(TranslationConstants.labelOf('xx'), 'xx');
    });
  });

  group('TranslatedChapter', () {
    test('knows when there was nothing to translate', () {
      const already = TranslatedChapter(
        chapterNumber: 3,
        html: '<p>Hola</p>',
        sourceLanguage: 'es',
        targetLanguage: 'es',
        provider: TranslationProvider.google,
      );
      const translated = TranslatedChapter(
        chapterNumber: 3,
        html: '<p>Hello</p>',
        sourceLanguage: 'en',
        targetLanguage: 'es',
        provider: TranslationProvider.google,
      );

      expect(already.isAlreadyInTarget, isTrue);
      expect(translated.isAlreadyInTarget, isFalse);
    });

    test('identifies itself by work, chapter and languages', () {
      const chapter = TranslatedChapter(
        chapterNumber: 3,
        html: '<p>Hola</p>',
        sourceLanguage: 'en',
        targetLanguage: 'es',
        provider: TranslationProvider.google,
      );

      expect(chapter.identityFor(7), isNot(chapter.identityFor(8)));
      expect(
        chapter.copyWith(targetLanguage: 'fr').identityFor(7),
        isNot(chapter.identityFor(7)),
      );
    });
  });
}