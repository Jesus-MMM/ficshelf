import 'package:flutter/foundation.dart';

import 'settings_entity.dart';

/// Proveedor de traducción automática.
///
/// Se persiste por [name], así que **no se deben reordenar los valores**: el
/// orden sólo importa para las listas de la interfaz, no para la persistencia.
enum TranslationProvider {
  google(
    label: 'Google Translate',
    notes: 'No API key needed. Best balance of quality and limits.',
    requiresApiKey: false,
    supportsAutoDetect: true,
  ),
  myMemory(
    label: 'MyMemory',
    notes: 'No API key needed, but it has a small daily word limit.',
    requiresApiKey: false,
    supportsAutoDetect: false,
  ),
  libreTranslate(
    label: 'LibreTranslate',
    notes: 'Open source. Many public servers ask for an API key.',
    requiresApiKey: false,
    supportsAutoDetect: true,
  ),
  deepl(
    label: 'DeepL',
    notes: 'Usually the best quality. Requires a free API key.',
    requiresApiKey: true,
    supportsAutoDetect: false,
  );

  const TranslationProvider({
    required this.label,
    required this.notes,
    required this.requiresApiKey,
    required this.supportsAutoDetect,
  });

  /// Nombre visible en la interfaz.
  final String label;

  /// Explicación corta de por qué este proveedor es o no la opción por defecto.
  final String notes;

  /// Si el proveedor no sirve sin credenciales.
  final bool requiresApiKey;

  /// Si el proveedor deduce el idioma de origen por sí mismo.
  ///
  /// Los que no lo hacen necesitan que el usuario elija el idioma del capítulo:
  /// pedirles "auto" no tiene sentido y la petición falla.
  final bool supportsAutoDetect;

  /// Si el proveedor sabe usar una clave, exija o no.
  ///
  /// LibreTranslate funciona sin clave en unos servidores públicos y la pide en
  /// otros, así que el campo se ofrece también ahí: rellenarlo no estorba y
  /// avoids el 403 en los que sí la exigen.
  bool get usesApiKey =>
      requiresApiKey || this == TranslationProvider.libreTranslate;

  /// Proveedores que funcionan sin configurar nada más.
  static List<TranslationProvider> get keyless => List.unmodifiable(
        values.where((provider) => !provider.requiresApiKey),
      );

  static TranslationProvider parse(String? raw) => values.firstWhere(
        (provider) => provider.name == raw,
        orElse: () => TranslationProvider.google,
      );
}

/// Un idioma del catálogo.
///
/// El [code] es ISO 639-1 en minúsculas, que es lo que aceptan Google,
/// MyMemory y LibreTranslate. DeepL usa su propia convención y la convierte en
/// [deeplCode].
@immutable
class TranslationLanguage {
  const TranslationLanguage(this.code, this.name, this.nativeName);

  final String code;
  final String name;
  final String nativeName;

  /// Nombre con el que se muestra en el selector.
  String get label => nativeName == name ? name : '$nativeName · $name';

  /// Código equivalente en DeepL, o `null` si ese proveedor no lo admite.
  String? get deeplCode => switch (code) {
        'pt' => 'PT-PT',
        'zh' => 'ZH',
        _ => code.toUpperCase(),
      };

  @override
  bool operator ==(Object other) => other is TranslationLanguage && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// Idioma del capítulo, deducido por el proveedor en cada traducción.
const String kAutoLanguage = 'auto';

/// Cómo se va a traducir: con qué proveedor, desde qué idioma y hacia cuál.
///
/// Se construye desde los ajustes ([SettingsEntity]) más la clave que vive en
/// el almacenamiento seguro. Es inmutable, así que la capa de datos no necesita
/// leer ajustes ni conocer la base de datos.
@immutable
class TranslationConfig {
  const TranslationConfig({
    required this.provider,
    required this.sourceLanguage,
    required this.targetLanguage,
    this.apiKey,
    this.libreEndpoint = defaultLibreEndpoint,
    this.deeplFreeTier = true,
  });

  final TranslationProvider provider;

  /// [kAutoLanguage] o el código del idioma en el que está el capítulo.
  final String sourceLanguage;

  final String targetLanguage;

  /// Clave del proveedor. Vive en el almacenamiento seguro, no en los ajustes.
  final String? apiKey;

  final String libreEndpoint;
  final bool deeplFreeTier;

  /// Extremo por defecto de LibreTranslate (instances públicas).
  static const String defaultLibreEndpoint = 'https://libretranslate.de';

  /// Idioma destino por defecto.
  static const String defaultTargetLanguage = 'es';

  factory TranslationConfig.fromSettings(
    SettingsEntity settings, {
    String? apiKey,
  }) =>
      TranslationConfig(
        provider: settings.translationProvider,
        sourceLanguage: settings.translationSourceLanguage,
        targetLanguage: settings.translationTargetLanguage,
        apiKey: apiKey,
        libreEndpoint: settings.translationLibreEndpoint,
        deeplFreeTier: settings.translationDeeplFreeTier,
      );

  /// true cuando el proveedor tiene todo lo que necesita para responder.
  ///
  /// LibreTranslate puede pedir clave en unos servidores y no en otros, así que
  /// se considera configurado sin ella; DeepL nunca lo es.
  bool get isConfigured =>
      !provider.requiresApiKey || (apiKey != null && apiKey!.trim().isNotEmpty);

  /// true cuando el idioma de origen está elegido a mano y ya coincide con el
  /// destino: traducir sería gastar red para devolver lo mismo.
  bool get needsTranslation => sourceLanguage != targetLanguage;

  /// Si la fuente no es un idioma concreto, no se puede saber sin traducir.
  bool get isSourceKnown => sourceLanguage != kAutoLanguage;

  /// Identidad de lo que afecta al resultado.
  ///
  /// Si cambia (proveedor, idiomas, plan de DeepL) las traducciones en caché
  /// dejan de servir y se descartan. La clave no entra: cambiarla no cambia el
  /// texto traducido.
  String get identity =>
      '${provider.name}|$sourceLanguage|$targetLanguage|$deeplFreeTier';

  TranslationConfig copyWith({
    TranslationProvider? provider,
    String? sourceLanguage,
    String? targetLanguage,
    String? apiKey,
    String? libreEndpoint,
    bool? deeplFreeTier,
  }) =>
      TranslationConfig(
        provider: provider ?? this.provider,
        sourceLanguage: sourceLanguage ?? this.sourceLanguage,
        targetLanguage: targetLanguage ?? this.targetLanguage,
        apiKey: apiKey ?? this.apiKey,
        libreEndpoint: libreEndpoint ?? this.libreEndpoint,
        deeplFreeTier: deeplFreeTier ?? this.deeplFreeTier,
      );
}

/// Un capítulo ya traducido.
@immutable
class TranslatedChapter {
  const TranslatedChapter({
    required this.chapterNumber,
    required this.html,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.provider,
  });

  final int chapterNumber;

  /// HTML del capítulo con el texto traducido y **el mismo marcado** que el
  /// original: si no se tradujo nada, es el HTML de origen sin cambios.
  final String html;

  /// Idioma real del capítulo. Si se pidió "auto", es el que detectó el
  /// proveedor; si no, coincide con el solicitado.
  final String sourceLanguage;

  final String targetLanguage;
  final TranslationProvider provider;

  /// El capítulo ya estaba escrito en el idioma destino: no hay nada que
  /// traducir y la app lo dice en vez de fingir que ha traducido algo.
  bool get isAlreadyInTarget => sourceLanguage == targetLanguage;

  /// Identidad del par capítulo/idiomas con el que se generó.
  String identityFor(int workId) =>
      'w$workId|c$chapterNumber|$provider|$sourceLanguage>$targetLanguage';

  TranslatedChapter copyWith({
    int? chapterNumber,
    String? html,
    String? sourceLanguage,
    String? targetLanguage,
    TranslationProvider? provider,
  }) =>
      TranslatedChapter(
        chapterNumber: chapterNumber ?? this.chapterNumber,
        html: html ?? this.html,
        sourceLanguage: sourceLanguage ?? this.sourceLanguage,
        targetLanguage: targetLanguage ?? this.targetLanguage,
        provider: provider ?? this.provider,
      );
}
