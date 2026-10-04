import 'package:flutter/material.dart';

import '../../../core/constants/translation_constants.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../domain/entities/translation_entity.dart';
import '../common/app_sheet.dart';

/// Selector de idioma.
///
/// Catálogo fijo en vez de los idiomas que declara cada proveedor: los cuatro
/// que hay implementados comparten este mismo catálogo, así que lo que cambia
/// según el proveedor es si se puede elegir "Detectado" y qué pares de idiomas
/// tienen sentido, no la lista en sí.
class LanguagePickerSheet extends StatefulWidget {
  const LanguagePickerSheet({
    super.key,
    required this.selected,
    required this.onSelect,
    this.allowAutoDetect = false,
  });

  final String selected;
  final ValueChanged<String> onSelect;
  final bool allowAutoDetect;

  static Future<void> show(
    BuildContext context, {
    required String selected,
    required ValueChanged<String> onSelect,
    bool allowAutoDetect = false,
  }) {
    return AppSheet.show<void>(
      context: context,
      child: LanguagePickerSheet(
        selected: selected,
        onSelect: onSelect,
        allowAutoDetect: allowAutoDetect,
      ),
    );
  }

  @override
  State<LanguagePickerSheet> createState() => _LanguagePickerSheetState();
}

class _LanguagePickerSheetState extends State<LanguagePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = _results();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeader(
          title: 'Language',
          subtitle: 'Search by name in any language',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            UiConstants.spaceXl,
            0,
            UiConstants.spaceXl,
            UiConstants.spaceSm,
          ),
          child: TextField(
            autofocus: false,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search languages',
            ),
            onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        Flexible(
          child: results.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(UiConstants.spaceXl),
                  child: Text(
                    'No language matches "$_query"',
                    style: context.textTheme.bodyMedium,
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final language = results[index];
                    final isAuto = language.code == kAutoLanguage;
                    return ListTile(
                      selected: language.code == widget.selected,
                      title: Text(
                        isAuto ? 'Detect automatically' : language.nativeName,
                      ),
                      subtitle: (!isAuto && language.nativeName != language.name)
                          ? Text(language.name)
                          : null,
                      trailing: language.code == widget.selected
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () {
                        widget.onSelect(language.code);
                        Navigator.of(context).maybePop();
                      },
                    );
                  },
                ),
        ),
        const SizedBox(height: UiConstants.spaceLg),
      ],
    );
  }

  /// Detección primero y luego el catálogo, filtrado por nombre.
  ///
  /// Se busca en los dos idiomas (nativo y traducido) para que quien escriba
  /// "spanish" encuentre Español sin saber en qué idioma está el catálogo.
  List<TranslationLanguage> _results() {
    final languages = <TranslationLanguage>[
      if (widget.allowAutoDetect)
        const TranslationLanguage(kAutoLanguage, 'Detected', 'Detected'),
      ...TranslationConstants.languages,
    ];
    if (_query.isEmpty) return languages;
    return languages
        .where(
          (language) =>
              language.code.contains(_query) ||
              language.name.toLowerCase().contains(_query) ||
              language.nativeName.toLowerCase().contains(_query),
        )
        .toList();
  }
}
