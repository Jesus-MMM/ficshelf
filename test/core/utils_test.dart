import 'package:ficshelf/core/theme/app_palette.dart';
import 'package:ficshelf/core/utils/debouncer.dart';
import 'package:ficshelf/core/utils/text_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextUtils.formatWordCount', () {
    test('keeps counts below one thousand as-is', () {
      expect(TextUtils.formatWordCount(0), '0');
      expect(TextUtils.formatWordCount(999), '999');
    });

    test('abbreviates thousands and millions', () {
      expect(TextUtils.formatWordCount(1000), '1.0k');
      expect(TextUtils.formatWordCount(12345), '12.3k');
      expect(TextUtils.formatWordCount(1500000), '1.5M');
    });
  });

  group('TextUtils.readingTime', () {
    test('rounds up to whole minutes', () {
      expect(TextUtils.readingTime(0), '<1 min');
      expect(TextUtils.readingTime(1), '1 min');
      expect(TextUtils.readingTime(200), '1 min');
      expect(TextUtils.readingTime(1000), '5 min');
    });

    test('switches to hours past sixty minutes', () {
      expect(TextUtils.readingTime(200 * 60), '1h');
      expect(TextUtils.readingTime(200 * 90), '1h 30m');
    });
  });

  group('TextUtils helpers', () {
    test('truncate only cuts when needed', () {
      expect(TextUtils.truncate('short', 10), 'short');
      expect(TextUtils.truncate('a much longer title', 6), 'a much...');
    });

    test('stripHtml removes tags but keeps text', () {
      expect(
        TextUtils.stripHtml('<p>Hello <em>world</em></p>'),
        'Hello world',
      );
    });

    test('timeAgo describes recent dates', () {
      final now = DateTime.now();
      expect(TextUtils.timeAgo(now), 'just now');
      expect(
        TextUtils.timeAgo(now.subtract(const Duration(minutes: 5))),
        '5m ago',
      );
      expect(
        TextUtils.timeAgo(now.subtract(const Duration(days: 3))),
        '3d ago',
      );
      expect(
        TextUtils.timeAgo(now.subtract(const Duration(days: 90))),
        '3mo ago',
      );
    });

    test('datePublished uses short English month names', () {
      expect(TextUtils.datePublished(DateTime(2026, 1, 9)), 'Jan 9, 2026');
      expect(TextUtils.datePublished(DateTime(2026, 12, 31)), 'Dec 31, 2026');
    });
  });

  group('parseWorkRating', () {
    test('accepts the full AO3 names', () {
      expect(parseWorkRating('General'), WorkRating.general);
      expect(parseWorkRating('Teen'), WorkRating.teen);
      expect(parseWorkRating('Mature'), WorkRating.mature);
      expect(parseWorkRating('Explicit'), WorkRating.explicit);
    });

    test('accepts the single letter codes', () {
      expect(parseWorkRating('G'), WorkRating.general);
      expect(parseWorkRating('M'), WorkRating.mature);
      expect(parseWorkRating('E'), WorkRating.explicit);
    });

    test('does not confuse one rating with another', () {
      // 'Mature' contains 't', que era el bug de la versión anterior.
      expect(parseWorkRating('Mature'), isNot(WorkRating.teen));
      expect(parseWorkRating('Explicit'), isNot(WorkRating.teen));
    });

    test('returns null for unknown values', () {
      expect(parseWorkRating(null), isNull);
      expect(parseWorkRating('Whatever'), isNull);
    });
  });

  group('workRatingLabel', () {
    test('labels every rating and falls back to Not Rated', () {
      expect(workRatingLabel('Mature'), 'Mature');
      expect(workRatingLabel('G'), 'General');
      expect(workRatingLabel(null), 'Not Rated');
    });
  });

  group('AppPalette.ratingColor', () {
    late AppPalette palette;

    setUp(() {
      palette = AppPalette.light;
    });

    test('gives every rating a distinct color', () {
      final colors = {
        palette.ratingColor('General'),
        palette.ratingColor('Teen'),
        palette.ratingColor('Mature'),
        palette.ratingColor('Explicit'),
      };
      expect(colors.length, 4);
    });

    test('never returns null, even without rating', () {
      expect(palette.ratingColor(null), palette.ratings[WorkRating.notRated]);
    });
  });

  group('Debouncer', () {
    // Con reloj real y retardos cortos: `fake_async` no es una dependencia del
    // proyecto y no merece la pena añadirla sólo para esto.
    test('only runs the last call of a burst', () async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 80));
      var calls = 0;

      debouncer(() => calls++);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      debouncer(() => calls++);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      debouncer(() => calls++);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(calls, 0, reason: 'still inside the debounce window');

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(calls, 1, reason: 'only the last call runs');
    });

    test('cancel drops the pending call', () async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 80));
      var calls = 0;

      debouncer(() => calls++);
      debouncer.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 160));

      expect(calls, 0);
    });
  });
}
