import 'package:ficshelf/domain/entities/chapter_entity.dart';
import 'package:ficshelf/domain/entities/reading_history_entity.dart';
import 'package:ficshelf/domain/entities/settings_entity.dart';
import 'package:ficshelf/presentation/providers/reader_provider.dart';
import 'package:ficshelf/presentation/widgets/reader/reader_settings_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Estado base con un capítulo cargado, para no repetir el `AsyncValue` en
/// cada prueba.
ReaderState readerStateWith({
  int workId = 42,
  int currentChapter = 2,
  int totalChapters = 5,
  List<ChapterEntity> loaded = const [
    ChapterEntity(workId: 42, number: 2, title: 'Arrival', words: 1200),
  ],
  ReadingHistoryEntity? savedProgress,
}) {
  return ReaderState(
    workId: workId,
    currentChapter: currentChapter,
    totalChapters: totalChapters,
    chapters: [AsyncValue.data(loaded.first)],
  ).copyWith(savedProgress: savedProgress);
}

void main() {
  group('historyIdFor', () {
    test('is stable for the same work and chapter', () {
      expect(historyIdFor(7, 3), 'work_7_ch_3');
      expect(historyIdFor(7, 3), historyIdFor(7, 3));
    });

    test('separates works and chapters', () {
      expect(historyIdFor(7, 3), isNot(historyIdFor(8, 3)));
      expect(historyIdFor(7, 3), isNot(historyIdFor(7, 4)));
    });
  });

  group('ReaderState', () {
    test('exposes the chapter being read', () {
      final state = readerStateWith();
      expect(state.currentEntity?.title, 'Arrival');
      expect(state.currentTitle, 'Arrival');
      expect(state.currentWordCount, 1200);
    });

    test('falls back to the chapter number when there is no title', () {
      final state = readerStateWith(
        loaded: const [ChapterEntity(workId: 42, number: 4, words: 10)],
        currentChapter: 4,
      );
      expect(state.currentTitle, 'Chapter 4');
      expect(state.currentWordCount, 10);
    });

    test('has no chapter while the requested one is not loaded', () {
      final state = readerStateWith(
        loaded: const [ChapterEntity(workId: 42, number: 2, words: 100)],
        currentChapter: 9,
      );
      expect(state.currentEntity, isNull);
      expect(state.currentTitle, 'Chapter 9');
      expect(state.currentWordCount, 0);
    });

    test('counts words from the text when AO3 does not send them', () {
      final state = readerStateWith(
        loaded: const [
          ChapterEntity(workId: 42, number: 2, text: 'one two three\nfour  five'),
        ],
      );
      expect(state.currentWordCount, 5);
    });

    test('restores a position only within the same chapter', () {
      final sameChapter = ReadingHistoryEntity(
        id: historyIdFor(42, 2),
        workId: 42,
        chapterNumber: 2,
        scrollPosition: 1200,
        lastReadAt: DateTime(2026, 1, 1),
      );

      expect(readerStateWith(savedProgress: sameChapter).hasSavedPositionInThisChapter, isTrue);
      expect(
        readerStateWith(savedProgress: sameChapter, currentChapter: 3)
            .hasSavedPositionInThisChapter,
        isFalse,
      );
    });

    test('does not restore a position of zero', () {
      final atTop = ReadingHistoryEntity(
        id: historyIdFor(42, 2),
        workId: 42,
        chapterNumber: 2,
        scrollPosition: 0,
        lastReadAt: DateTime(2026, 1, 1),
      );
      expect(readerStateWith(savedProgress: atTop).hasSavedPositionInThisChapter, isFalse);
    });

    test('copyWith clears the error only when asked', () {
      final withError = readerStateWith().copyWith(error: 'boom');
      expect(withError.error, 'boom');
      expect(withError.copyWith().error, 'boom');
      expect(withError.copyWith(clearError: true).error, isNull);
    });
  });

  group('ReaderPaperChoice', () {
    test('maps settings and brightness to a paper', () {
      const settings = SettingsEntity();
      expect(
        ReaderPaperChoice.fromSettings(settings, Brightness.light),
        ReaderPaperChoice.paper,
      );
      expect(
        ReaderPaperChoice.fromSettings(settings, Brightness.dark),
        ReaderPaperChoice.night,
      );
      expect(
        ReaderPaperChoice.fromSettings(
          settings.copyWith(useSepiaMode: true),
          Brightness.light,
        ),
        ReaderPaperChoice.sepia,
      );
      expect(
        ReaderPaperChoice.fromSettings(
          settings.copyWith(useAmoledDark: true),
          Brightness.dark,
        ),
        ReaderPaperChoice.amoled,
      );
    });

    test('round trips every paper through the persisted flags', () {
      const settings = SettingsEntity();
      for (final choice in ReaderPaperChoice.values) {
        final applied = choice.applyTo(settings);
        final restored = ReaderPaperChoice.fromSettings(
          applied,
          applied.themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        expect(restored, choice, reason: 'round trip of ${choice.label}');
      }
    });

    test('keeps the flags mutually exclusive', () {
      const settings = SettingsEntity();
      final sepia = ReaderPaperChoice.sepia.applyTo(settings);
      expect(sepia.useSepiaMode, isTrue);
      expect(sepia.useAmoledDark, isFalse);

      final amoled = ReaderPaperChoice.amoled.applyTo(settings);
      expect(amoled.useSepiaMode, isFalse);
      expect(amoled.useAmoledDark, isTrue);
    });

    test('sets a matching theme mode', () {
      const settings = SettingsEntity();
      expect(
        ReaderPaperChoice.paper.applyTo(settings).themeMode,
        ThemeMode.light,
      );
      expect(
        ReaderPaperChoice.night.applyTo(settings).themeMode,
        ThemeMode.dark,
      );
    });
  });
}
