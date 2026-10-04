import '../../domain/entities/translation_entity.dart';

/// Datos que la traducción automática necesita saber de forma estática.
class TranslationConstants {
  TranslationConstants._();

  /// Clave de la API key en el almacenamiento seguro.
  static const String apiKeyStorageKey = 'translation_api_key';

  /// Longitud mínima (sin contar espacios) para que un nodo de texto se
  /// considere traducible.
  ///
  /// Por debajo de esto sólo hay puntuación o separadores: traducirlos produce
  /// basura y, en el caso de los guiones de AO3, cambia el ritmo de la escena.
  static const int minTranslatableCharacters = 2;

  /// Delimitador de línea usado al agrupar varios nodos en una sola petición.
  ///
  /// Los proveedores conservan los saltos de línea y los números al principio
  /// de la línea, que es lo que permite devolver cada línea a su nodo.
  static const String batchLinePrefix = '[';

  /// Idioma destino por defecto al abrir la app por primera vez.
  ///
  /// Vive aquí y no en los ajustes porque los tres sitios que lo necesitan
  /// (ajustes, entidad y modelo) la referencian desde el mismo valor.
  static const String defaultTargetLanguage = TranslationConfig.defaultTargetLanguage;

  /// Catálogo de idiomas ofrecidos en la interfaz.
  ///
  /// Los códigos son ISO 639-1 en minúsculas: es lo que aceptan Google,
  /// MyMemory y LibreTranslate. Los proveedores con convención propia
  /// (DeepL) convierten el código en [TranslationLanguage.deeplCode].
  static const List<TranslationLanguage> languages = <TranslationLanguage>[
    TranslationLanguage('af', 'Afrikaans', 'Afrikaans'),
    TranslationLanguage('ar', 'Arabic', 'العربية'),
    TranslationLanguage('bg', 'Bulgarian', 'Български'),
    TranslationLanguage('bn', 'Bengali', 'বাংলা'),
    TranslationLanguage('ca', 'Catalan', 'Català'),
    TranslationLanguage('cs', 'Czech', 'Čeština'),
    TranslationLanguage('da', 'Danish', 'Dansk'),
    TranslationLanguage('de', 'German', 'Deutsch'),
    TranslationLanguage('el', 'Greek', 'Ελληνικά'),
    TranslationLanguage('en', 'English', 'English'),
    TranslationLanguage('es', 'Spanish', 'Español'),
    TranslationLanguage('et', 'Estonian', 'Eesti'),
    TranslationLanguage('fa', 'Persian', 'فارسی'),
    TranslationLanguage('fi', 'Finnish', 'Suomi'),
    TranslationLanguage('fr', 'French', 'Français'),
    TranslationLanguage('ga', 'Irish', 'Gaeilge'),
    TranslationLanguage('he', 'Hebrew', 'עברית'),
    TranslationLanguage('hi', 'Hindi', 'हिन्दी'),
    TranslationLanguage('hr', 'Croatian', 'Hrvatski'),
    TranslationLanguage('hu', 'Hungarian', 'Magyar'),
    TranslationLanguage('id', 'Indonesian', 'Bahasa Indonesia'),
    TranslationLanguage('is', 'Icelandic', 'Íslenska'),
    TranslationLanguage('it', 'Italian', 'Italiano'),
    TranslationLanguage('ja', 'Japanese', '日本語'),
    TranslationLanguage('ko', 'Korean', '한국어'),
    TranslationLanguage('lt', 'Lithuanian', 'Lietuvių'),
    TranslationLanguage('lv', 'Latvian', 'Latviešu'),
    TranslationLanguage('ms', 'Malay', 'Bahasa Melayu'),
    TranslationLanguage('nb', 'Norwegian', 'Norsk bokmål'),
    TranslationLanguage('nl', 'Dutch', 'Nederlands'),
    TranslationLanguage('pl', 'Polish', 'Polski'),
    TranslationLanguage('pt', 'Portuguese', 'Português'),
    TranslationLanguage('ro', 'Romanian', 'Română'),
    TranslationLanguage('ru', 'Russian', 'Русский'),
    TranslationLanguage('sk', 'Slovak', 'Slovenčina'),
    TranslationLanguage('sl', 'Slovenian', 'Slovenščina'),
    TranslationLanguage('sr', 'Serbian', 'Српски'),
    TranslationLanguage('sv', 'Swedish', 'Svenska'),
    TranslationLanguage('th', 'Thai', 'ไทย'),
    TranslationLanguage('tr', 'Turkish', 'Türkçe'),
    TranslationLanguage('uk', 'Ukrainian', 'Українська'),
    TranslationLanguage('vi', 'Vietnamese', 'Tiếng Việt'),
    TranslationLanguage('zh', 'Chinese', '中文'),
  ];

  /// Nombre legible de un código de idioma, con reserva al propio código.
  static String labelOf(String code) {
    if (code == kAutoLanguage) return 'Detected';
    for (final language in languages) {
      if (language.code == code) return language.label;
    }
    return code;
  }

  /// Nombre legible corto (sólo el nativo), para chips y líneas de estado.
  static String shortLabelOf(String code) {
    if (code == kAutoLanguage) return 'Detected';
    for (final language in languages) {
      if (language.code == code) return language.nativeName;
    }
    return code;
  }
}
