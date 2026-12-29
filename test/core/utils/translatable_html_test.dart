import 'dart:convert';

import 'package:ficshelf/core/utils/translatable_html.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TranslatableHtml collection', () {
    test('leaves markup untouched before anything is translated', () {
      final html = TranslatableHtml('<p>Hello <em>world</em></p>');

      expect(html.itemCount, 2, reason: 'one piece per node until the budget says otherwise');
      expect(html.batches, isEmpty);
      expect(html.html, '<p>Hello <em>world</em></p>');
    });

    test('ignores elements whose content is not prose', () {
      final html = TranslatableHtml(
        '<p>Keep this one</p>'
        '<pre>keep this too</pre>'
        '<code>and this</code>'
        '<script>var a = 1;</script>'
        '<style>p { color: red; }</style>',
      );

      expect(html.nodes.map((node) => node.data), ['Keep this one']);
    });

    test('ignores nodes with nothing worth translating', () {
      final html = TranslatableHtml('<p><em>a</em>  spaced  </p>');

      expect(html.nodes.map((node) => node.data), ['  spaced  ']);
    });

    test('exposes the plain text for language detection', () {
      final html = TranslatableHtml('<p>Hello <em>world</em></p>');

      expect(html.plainText, 'Hello world');
    });
  });

  group('TranslatableHtml batching', () {
    test('keeps a short paragraph in a single unnumbered request', () {
      final html = TranslatableHtml('<p>Hello world</p>');
      final batches = html.plan(maxBytes: 3500);

      expect(batches, hasLength(1));
      expect(batches.single.payload, 'Hello world');
      expect(batches.single.startIndex, 0);
      expect(html.itemCount, 1);
    });

    test('numbers the items when one request carries several', () {
      final html = TranslatableHtml('<p>First line</p><p>Second line</p>');
      final batches = html.plan(maxBytes: 3500);

      expect(batches, hasLength(1));
      expect(batches.single.payload, '[1] First line\n[2] Second line');
      expect(batches.single.startIndex, 0);
    });

    test('splits nodes so no request goes over the budget', () {
      final html = TranslatableHtml(
        '<p>${'word ' * 60}</p><p>another whole paragraph of prose</p>',
      );
      final batches = html.plan(maxBytes: 120);

      expect(batches.length, greaterThan(1));
      for (final batch in batches) {
        expect(batch.payload.length, lessThanOrEqualTo(120 + 8));
      }
      expect(
        batches.expand((batch) => batch.items).length,
        html.itemCount,
        reason: 'every piece must end up in exactly one batch',
      );
    });

    test('reuses the plan when the budget does not change', () {
      final html = TranslatableHtml('<p>Hello world</p>');

      expect(html.plan(maxBytes: 100), same(html.plan(maxBytes: 100)));
      expect(html.plan(maxBytes: 100), isNot(same(html.plan(maxBytes: 50))));
    });

    test('splits a long word by characters instead of giving up', () {
      final pieces = TranslatableHtml.splitToFit(
        'abcdefghijklmnop',
        maxBytes: 8,
      );

      expect(pieces.join(), 'abcdefghijklmnop');
      for (final piece in pieces) {
        expect(piece.length, lessThanOrEqualTo(8));
      }
    });

    test('counts UTF-8 bytes, not characters', () {
      final pieces = TranslatableHtml.splitToFit('áéíóúáéíóú', maxBytes: 8);

      expect(pieces, hasLength(3));
      expect(pieces.every((piece) => utf8.encode(piece).length <= 8), isTrue);
      expect(pieces.join(), 'áéíóúáéíóú');
    });
  });

  group('HtmlTranslationBatch.read', () {
    HtmlTranslationBatch batchOf(List<String> texts, {int maxBytes = 3500}) {
      final html = TranslatableHtml(
        texts.map((text) => '<p>$text</p>').join(),
      );
      return html.plan(maxBytes: maxBytes).single;
    }

    test('returns the plain answer for a single item', () {
      final batch = batchOf(['Hello world']);

      expect(batch.read('Hola mundo'), ['Hola mundo']);
    });

    test('falls back to the original when the answer is empty', () {
      final batch = batchOf(['Hello world']);

      expect(batch.read('   '), ['Hello world']);
    });

    test('maps a numbered answer back to its items', () {
      final batch = batchOf(['First line', 'Second line']);

      expect(
        batch.read('[1] Primera línea\n[2] Segunda línea'),
        ['Primera línea', 'Segunda línea'],
      );
    });

    test('downloads keep wrapped text and reject missing markers', () {
      final batch = batchOf(['First line', 'Second line']);
      expect(batch.read('[1] Primera\nlínea [2] Segunda', strict: true),
          ['Primera\nlínea', 'Segunda']);
      for (final reply in ['[1] Una\nOtra', '[1] Una [1] Otra', '[1] Una [2]']) {
        expect(() => batch.read(reply, strict: true), throwsFormatException);
      }
    });

    test('assigns by position when the provider renumbers', () {
      final batch = batchOf(['First line', 'Second line']);

      expect(
        batch.read('Primera línea\nSegunda línea'),
        ['Primera línea', 'Segunda línea'],
      );
    });

    test('keeps the original text when the answer cannot be read', () {
      final batch = batchOf(['First line', 'Second line']);

      expect(
        batch.read('one single blob of prose'),
        ['First line', 'Second line'],
      );
    });
  });

  group('TranslatableHtml.apply', () {
    test('keeps the tags and only swaps the text', () {
      final html = TranslatableHtml(
        '<p>Hello <em>world</em>, how are you?</p>'
        '<blockquote>Second <a href="https://ao3.org/x">paragraph</a></blockquote>',
      );
      expect(html.nodes.map((node) => node.data), [
        'Hello ',
        'world',
        ', how are you?',
        'Second ',
        'paragraph',
      ]);

      final batch = html.plan(maxBytes: 3500).single;
      html.apply(batch.read('[1] Hola\n[2] mundo\n[3], ¿cómo estás?\n[4] Segundo\n[5] párrafo'));

      expect(
        html.html,
        '<p>Hola <em>mundo</em>, ¿cómo estás?</p>'
        '<blockquote>Segundo <a href="https://ao3.org/x">párrafo</a></blockquote>',
      );
    });

    test('returns one value per item for the whole chapter', () {
      final html = TranslatableHtml(
        '<p>First line</p><p>Second line</p><p>Third line</p>',
      );
      final translated = html.plan(maxBytes: 3500).expand((batch) {
        return batch.read(batch.payload.replaceAll('line', 'línea'));
      }).toList();

      expect(translated, hasLength(html.itemCount));

      html.apply(translated);

      expect(
        html.html,
        '<p>First línea</p><p>Second línea</p><p>Third línea</p>',
      );
    });

    test('keeps the surrounding whitespace of the original node', () {
      final html = TranslatableHtml('<p>\n  Hello world\n</p>');
      final batches = html.plan(maxBytes: 3500);
      html.apply([batches.single.read('Hola mundo').single]);

      expect(html.html, '<p>\n  Hola mundo\n</p>');
    });

    test('leaves the fragment alone when there is nothing to apply', () {
      final html = TranslatableHtml('<p>Hello world</p>');
      html.plan(maxBytes: 3500);

      html.apply([]);

      expect(html.html, '<p>Hello world</p>');
    });
  });
}
