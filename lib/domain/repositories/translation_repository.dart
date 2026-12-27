import '../../core/errors/result.dart';
import '../entities/translation_entity.dart';

/// Traducción automática de capítulos mediante proveedores externos.
abstract class TranslationRepository {
  /// Traduce el HTML de un capítulo conservando su marcado.
  ///
  /// Devuelve el HTML original (sin cambios) cuando la traducción no aporta
  /// nada, por ejemplo porque el capítulo ya estaba en el idioma destino.
  Future<Result<TranslatedChapter>> translateChapter({
    required int chapterNumber,
    bool refresh = false,
    required String html,
    required TranslationConfig config,
  });

  /// Traduce un fragmento de texto plano.
  ///
  /// Se usa para la vista previa del capítulo, donde no interesa conservar
  /// el formato.
  Future<Result<String>> translateText({
    required String text,
    required TranslationConfig config,
  });

  /// Olvida las traducciones ya calculadas.
  void clearCache();
}
