import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as parser;

import '../constants/translation_constants.dart';

/// Un trozo de texto traducible, pendiente de escribir en su nodo de origen.
class HtmlTranslationItem {
  const HtmlTranslationItem({
    required this.nodeIndex,
    required this.pieceIndex,
    required this.text,
  });

  /// Nodo de texto de destino.
  final int nodeIndex;

  /// Posición del trozo dentro de los de su nodo.
  final int pieceIndex;

  final String text;
}

/// Una petición: hasta el presupuesto de bytes UTF-8 del proveedor.
///
/// Los lotes de un solo trozo no llevan numeración: es el caso más común (un
/// párrafo plano) y no merece el riesgo de que el proveedor toque los
/// marcadores del resto.
class HtmlTranslationBatch {
  const HtmlTranslationBatch({required this.items, required this.startIndex});

  /// Trozos a traducir, en orden de documento.
  final List<HtmlTranslationItem> items;

  /// Índice de [items.first] dentro de la lista global de trozos.
  final int startIndex;

  /// Texto que se manda al proveedor.
  String get payload => _payload(false);

  // Un solo renglón por fragmento para las ediciones sin conexión.
  String get downloadPayload => _payload(true);

  String _payload(bool normalize) => items.length == 1
      ? items.first.text
      : items
            .asMap()
            .entries
            .map(
              (entry) =>
                  '[${entry.key + 1}] ${normalize ? entry.value.text.trim().replaceAll(RegExp(r"[\r\n]+"), " ") : entry.value.text}',
            )
            .join('\n');

  /// Reparte lo que respondió el proveedor entre los trozos de este lote.
  ///
  /// Devuelve siempre un elemento por trozo del lote, con el texto original si
  /// la respuesta no se pudo interpretar, para que quien llama pueda aplicarla
  /// sin desalinear el resto del capítulo.
  List<String> read(String response, {bool strict = false}) {
    if (items.length == 1) {
      final text = response.trim();
      if (strict && text.isEmpty) {
        throw const FormatException('Empty translation');
      }
      return [text.isEmpty ? items.first.text : text];
    }

    if (strict) {
      // Algunos proveedores unen líneas o parten un párrafo. Usar todos los
      // marcadores consecutivos, sin descartar texto entre ellos.
      final markers = RegExp(r'\[\s*(\d+)\s*\]').allMatches(response).toList();
      if (markers.isEmpty) {
        final lines = const LineSplitter()
            .convert(response)
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList();
        if (lines.length != items.length) {
          throw const FormatException('Incomplete translation');
        }
        return lines;
      } else {
        if (markers.length != items.length ||
            response.substring(0, markers.first.start).trim().isNotEmpty) {
          throw const FormatException('Incomplete translation');
        }
        return List.generate(items.length, (i) {
          final end = i + 1 < markers.length
              ? markers[i + 1].start
              : response.length;
          final text = response.substring(markers[i].end, end).trim();
          if (int.tryParse(markers[i][1]!) != i + 1 || text.isEmpty) {
            throw const FormatException('Invalid translation fragment');
          }
          return text;
        });
      }
    }
    final byIndex = <int, String>{};
    for (final line in const LineSplitter().convert(response)) {
      if (line.trim().isEmpty) continue;
      final match = _lineMarker.firstMatch(line);
      if (match == null) continue;
      final index = int.tryParse(match.group(1) ?? '');
      if (index == null || index < 1 || index > items.length) continue;
      byIndex[index] = match.group(2) ?? '';
    }
    if (byIndex.length == items.length) {
      return [for (var i = 1; i <= items.length; i++) byIndex[i] ?? ''];
    }

    // Algún marcador se perdió. Si las líneas coinciden en número se asignan
    // por posición: es lo que devuelven los proveedores cuando respetan los
    // saltos de línea pero reescriben la numeración.
    final lines = const LineSplitter()
        .convert(response)
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.length == items.length) {
      return [for (var i = 0; i < items.length; i++) lines[i].trim()];
    }

    // Forma irreconocible: se conserva el original de este lote en vez de
    // escribir texto arbitrario dentro del capítulo.
    return [for (final item in items) item.text];
  }

  static final RegExp _lineMarker = RegExp(
    r'^\s*\[?(\d{1,3})\]?[\.\):]?\s*(.*)$',
  );
}

/// Traducción de HTML conservando el marcado original.
///
/// El capítulo de AO3 llega como `innerHtml` con `<p>`, `<em>`, `<blockquote>`,
/// `<a>`... Mandar eso entero a un traductor rompe el formato, así que sólo se
/// traducen los nodos de texto y cada traducción se vuelve a escribir en su
/// nodo: el resultado conserva etiquetas, atributos y orden.
///
/// Se traduce nodo a nodo en vez de aplanar el párrafo y reconstruirlo después
/// a propósito. `<em>` e `<i>` son constantes en la prosa de AO3, y mover el
/// texto de una cursiva al principio de su párrafo deja el formato peor que no
/// traducirlo. El precio es que una frase partida entre dos nodos se traduce por
/// partes: un compromiso mucho menos destructivo, y reversible con un toque en
/// "ver original".
class TranslatableHtml {
  TranslatableHtml(String html) : _fragment = parser.parseFragment(html);

  final dom.DocumentFragment _fragment;

  /// Nodos de texto con algo traducible, en orden de documento.
  late final List<dom.Text> nodes = _collectNodes(_fragment);

  List<List<String>>? _pieces;
  List<HtmlTranslationBatch> _batches = const [];
  int? _plannedBudget;

  /// Texto plano del HTML, sin marcado. Sirve para detectores de idioma.
  String get plainText => _fragment.text ?? '';

  /// Número de trozos a traducir.
  ///
  /// Antes de [plan] se cuenta un trozo por nodo, que es lo que ocurre con
  /// cualquier presupuesto que dé abasto; el dato exacto sólo existe después de
  /// trocear, porque depende del límite de bytes del proveedor.
  int get itemCount =>
      _pieces?.fold<int>(0, (sum, group) => sum + group.length) ?? nodes.length;

  /// Lotes planificados por [plan].
  List<HtmlTranslationBatch> get batches => _batches;

  /// HTML resultante. Sin [apply] es el original sin cambios.
  String get html => _fragment.outerHtml;

  /// Reparte el HTML en lotes que no superan [maxBytes] UTF-8 por petición.
  ///
  /// Replanificar con otro presupuesto vuelve a trocear desde cero, así que sólo
  /// se hace si el capítulo se vuelve a pedir con otro proveedor: tras [apply]
  /// los nodos ya no contienen el texto original.
  List<HtmlTranslationBatch> plan({required int maxBytes}) {
    final budget = maxBytes <= 0 ? 1 : maxBytes;
    if (_batches.isNotEmpty && _plannedBudget == budget) return _batches;

    final pieces = <List<String>>[
      for (final node in nodes) splitToFit(node.data, maxBytes: budget),
    ];
    _pieces = pieces;
    _plannedBudget = budget;

    final batches = <HtmlTranslationBatch>[];
    var current = <HtmlTranslationItem>[];
    var currentBytes = 0;
    var index = 0;

    for (var node = 0; node < pieces.length; node++) {
      for (var piece = 0; piece < pieces[node].length; piece++) {
        final text = pieces[node][piece];
        final cost = _costOf(text, position: current.length + 1);
        if (current.isNotEmpty && currentBytes + cost > budget) {
          batches.add(
            HtmlTranslationBatch(
              items: List.of(current),
              startIndex: index - current.length,
            ),
          );
          current = <HtmlTranslationItem>[];
          currentBytes = 0;
        }
        current.add(
          HtmlTranslationItem(nodeIndex: node, pieceIndex: piece, text: text),
        );
        currentBytes += cost;
        index++;
      }
    }
    if (current.isNotEmpty) {
      batches.add(
        HtmlTranslationBatch(
          items: List.of(current),
          startIndex: index - current.length,
        ),
      );
    }

    _batches = batches;
    return batches;
  }

  /// Escribe las traducciones sobre sus nodos.
  ///
  /// [translated] es la concatenación de lo que devolvió
  /// [HtmlTranslationBatch.read] para cada lote de [plan], en ese orden. Cada
  /// nodo recibe sus trozos unidos y conserva los espacios que lo rodeaban en el
  /// original, que es lo que mantiene el HTML de AO3 legible.
  void apply(List<String> translated) {
    final pieces = _pieces;
    if (pieces == null || translated.isEmpty) return;

    var cursor = 0;
    for (final batch in _batches) {
      for (final item in batch.items) {
        if (cursor >= translated.length) return;
        pieces[item.nodeIndex][item.pieceIndex] = translated[cursor];
        cursor++;
      }
    }

    for (var node = 0; node < nodes.length; node++) {
      final joined = pieces[node].map((piece) => piece.trim()).join(' ').trim();
      if (joined.isEmpty) continue;
      nodes[node].data = _withWhitespaceLike(nodes[node].data, joined);
    }
  }

  /// Bytes que ocupa un trozo en la petición, contando su numeración.
  static int _costOf(String text, {required int position}) =>
      utf8.encode(text).length +
      (position > 1 ? position.toString().length + 4 : 0);

  /// Reconstruye el patrón de espacios del original alrededor de [translated].
  static String _withWhitespaceLike(String original, String translated) {
    final trimmed = original.trim();
    if (trimmed.isEmpty) return original;
    final leading = original.substring(0, original.indexOf(trimmed));
    final trailing = original.substring(
      original.lastIndexOf(trimmed) + trimmed.length,
    );
    return '$leading$translated$trailing';
  }

  static List<dom.Text> _collectNodes(dom.Node parent) {
    final found = <dom.Text>[];
    // Copia primero: al aplicar se reescriben los nodos, no la lista.
    for (final child in List<dom.Node>.of(parent.nodes)) {
      if (child.nodeType == dom.Node.TEXT_NODE) {
        final text = (child as dom.Text).data;
        if (_isTranslatable(text)) found.add(child);
        continue;
      }
      if (child.nodeType != dom.Node.ELEMENT_NODE) continue;
      final element = child as dom.Element;
      if (_skippedElements.contains(element.localName)) continue;
      found.addAll(_collectNodes(element));
    }
    return found;
  }

  static bool _isTranslatable(String text) =>
      text.trim().length >= TranslationConstants.minTranslatableCharacters;

  /// Elementos cuyo contenido no es prosa: traducirlos lo destruye.
  static const Set<String> _skippedElements = {
    'script',
    'style',
    'textarea',
    'code',
    'pre',
  };

  /// Divide un nodo de texto en trozos que quepan en una petición.
  ///
  /// Primero por frases, luego por palabras y, como último recurso, por
  /// caracteres: un bloque de diálogo sin puntuación ni espacios (el peor caso
  /// de la prosa de AO3) tiene que poder traducirse igualmente.
  static List<String> splitToFit(String text, {required int maxBytes}) {
    final budget = maxBytes <= 0 ? 1 : maxBytes;
    if (utf8.encode(text).length <= budget) return [text];

    final sentences = _splitAfterSentences(text);
    if (sentences.length > 1) {
      return [
        for (final sentence in sentences)
          ...splitToFit(sentence, maxBytes: budget),
      ];
    }

    final words = _splitByWords(text, budget);
    if (words.length > 1) return words;

    return _splitByCharacters(text, budget);
  }

  static List<String> _splitAfterSentences(String text) {
    final pieces = <String>[];
    var start = 0;
    for (final match in RegExp(r'[.!?…]+[\s]+').allMatches(text)) {
      if (match.end <= start) continue;
      pieces.add(text.substring(start, match.end));
      start = match.end;
    }
    if (start < text.length) pieces.add(text.substring(start));
    return pieces.where((piece) => piece.trim().isNotEmpty).toList();
  }

  static List<String> _splitByWords(String text, int maxBytes) {
    final pieces = <String>[];
    var buffer = StringBuffer();
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      if (buffer.isEmpty) {
        buffer = StringBuffer(word);
        continue;
      }
      final candidate = '$buffer $word';
      if (utf8.encode(candidate).length > maxBytes) {
        pieces.add(buffer.toString());
        buffer = StringBuffer(word);
      } else {
        buffer = StringBuffer(candidate);
      }
    }
    if (buffer.isNotEmpty) pieces.add(buffer.toString());
    return pieces;
  }

  /// Último recurso: cortar por caracteres, medidos en bytes.
  ///
  /// Se recorre por runes, no por unidades de código, para no partir un emoji ni
  /// un carácter acentuado en dos.
  static List<String> _splitByCharacters(String text, int maxBytes) {
    final pieces = <String>[];
    var buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      if (buffer.isNotEmpty && utf8.encode('$buffer$char').length > maxBytes) {
        pieces.add(buffer.toString());
        buffer = StringBuffer();
      }
      buffer.write(char);
    }
    if (buffer.isNotEmpty) pieces.add(buffer.toString());
    return pieces;
  }
}
