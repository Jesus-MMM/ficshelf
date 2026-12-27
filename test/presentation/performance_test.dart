import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/domain/entities/chapter_entity.dart';
import 'package:ficshelf/domain/entities/reading_history_entity.dart';
import 'package:ficshelf/domain/entities/settings_entity.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:ficshelf/domain/repositories/history_repository.dart';
import 'package:ficshelf/domain/repositories/settings_repository.dart';
import 'package:ficshelf/domain/repositories/work_repository.dart';
import 'package:ficshelf/presentation/pages/reader/reader_page.dart';
import 'package:ficshelf/presentation/pages/story_detail/story_detail_page.dart';
import 'package:ficshelf/presentation/providers/history_provider.dart';
import 'package:ficshelf/presentation/providers/library_provider.dart';
import 'package:ficshelf/presentation/providers/reader_provider.dart';
import 'package:ficshelf/presentation/providers/settings_provider.dart';
import 'package:ficshelf/presentation/providers/work_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements HistoryRepository, SettingsRepository, WorkRepository {
  final writes = <ReadingHistoryEntity>[];
  final settings = <SettingsEntity>[];

  @override
  Future<Result<ReadingHistoryEntity?>> getReadingProgress(int workId) async =>
      const Success(null);

  @override
  Future<Result<WorkEntity>> getWork(int workId) async =>
      Success(WorkEntity(id: workId, title: 'Test', nchapters: 2));

  @override
  Future<Result<void>> saveReadingProgress(ReadingHistoryEntity entry) async {
    writes.add(entry);
    return const Success(null);
  }

  @override
  Future<Result<ChapterEntity>> getChapter(int id, int number) async => Success(
    ChapterEntity(
      workId: id,
      number: number,
      totalChapters: 2,
      text: '<p>Reading position</p>' * 40,
    ),
  );

  @override
  Future<Result<SettingsEntity>> getSettings() async =>
      const Success(SettingsEntity());

  @override
  Future<Result<void>> saveSettings(SettingsEntity value) async {
    settings.add(value);
    return const Success(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('reader overlays stay hidden on scroll and never move the text', (
    tester,
  ) async {
    final store = _Store();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workRepositoryProvider.overrideWithValue(store),
          historyRepositoryProvider.overrideWithValue(store),
          settingsRepositoryProvider.overrideWithValue(store),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(top: 32, bottom: 16)),
            child: ReaderPage(workId: 42, initialChapter: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controls = find.byTooltip('Reading settings');
    final text = find.byType(Html);
    final bar = find.ancestor(of: controls, matching: find.byType(Row));
    expect(tester.getTopLeft(bar).dy, 32);
    final start = tester.getTopLeft(text);
    const center = Offset(400, 300);
    await tester.dragFrom(center, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(controls, findsNothing);
    expect(tester.getTopLeft(text).dy, lessThan(start.dy));
    await tester.dragFrom(center, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(controls, findsNothing);
    final readingPosition = tester.getTopLeft(text);
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(controls, findsOneWidget);
    expect(tester.getTopLeft(text), readingPosition);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(controls, findsNothing);
    expect(tester.getTopLeft(text), readingPosition);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('controls and prefetch reuse the rendered chapter', (
    tester,
  ) async {
    final store = _Store();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workRepositoryProvider.overrideWithValue(store),
          historyRepositoryProvider.overrideWithValue(store),
          settingsRepositoryProvider.overrideWithValue(store),
        ],
        child: const MaterialApp(
          home: ReaderPage(workId: 42, initialChapter: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chapter = tester.widget<Html>(find.byType(Html));
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Reading settings'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(tester.widget<Html>(find.byType(Html)), same(chapter));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('scroll, chapter transition and exit preserve the last offset', (
    tester,
  ) async {
    final store = _Store();
    final container = ProviderContainer(
      overrides: [
        historyRepositoryProvider.overrideWithValue(store),
        workRepositoryProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(readerProvider(42), (_, _) {});
    final reader = container.read(readerProvider(42).notifier);
    await reader.loadChapter(1);
    for (var i = 1; i <= 100; i++) {
      reader.reportScrollPosition(i.toDouble());
    }
    expect(store.writes, isEmpty);
    await reader.loadChapter(2);
    expect(store.writes.single.chapterNumber, 1);
    expect(store.writes.single.scrollPosition, 100);
    reader.reportScrollPosition(900);
    await reader.markChapterFinished();
    await reader.markChapterFinished();
    expect(store.writes.length, 2);
    expect(store.writes.last.completed, isTrue);
    reader.reportScrollPosition(890);
    sub.close();
    await tester.pump();
    expect(store.writes.last.scrollPosition, 890);
    expect(store.writes.last.chapterNumber, 2);
    await tester.pump(const Duration(seconds: 3));
    expect(store.writes.length, 3);
  });

  testWidgets('slider persists only the latest value on release', (
    tester,
  ) async {
    final store = _Store();
    final notifier = SettingsNotifier(store);
    addTearDown(notifier.dispose);
    await tester.pump();
    for (var i = 14; i <= 24; i++) {
      await notifier.updateReaderFontSize(i.toDouble(), debounceSave: true);
    }
    expect(store.settings, isEmpty);
    await notifier.flushPendingSave();
    await tester.pump(const Duration(seconds: 1));
    expect(store.settings.single.readerFontSize, 24);
  });

  testWidgets('a 500 chapter detail mounts only nearby rows', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workDetailsProvider(1).overrideWith(
            (_) async => WorkEntity(id: 1, title: 'Test', nchapters: 500),
          ),
          readingProgressProvider(1).overrideWith((_) async => null),
          isFavoriteProvider(1).overrideWith((_) async => false),
        ],
        child: const MaterialApp(home: StoryDetailPage(workId: 1)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(
      find.byType(ListTile, skipOffstage: false).evaluate().length,
      inInclusiveRange(1, 40),
    );
  });
}
