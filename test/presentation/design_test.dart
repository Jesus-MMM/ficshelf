import 'package:ficshelf/core/theme/app_theme.dart';
import 'package:ficshelf/domain/entities/settings_entity.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:ficshelf/presentation/pages/reader/reader_page.dart';
import 'package:ficshelf/presentation/widgets/common/skeletons.dart';
import 'package:ficshelf/presentation/widgets/download_options.dart';
import 'package:ficshelf/presentation/widgets/work/work_card.dart';
import 'package:ficshelf/presentation/widgets/work/work_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Chapter picker opens near the current chapter', (tester) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChapterListSheet(
            totalChapters: 500,
            currentChapter: 438,
            onSelect: (value) => selected = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chapter 1'), findsNothing);
    expect(find.text('Chapter 438'), findsOneWidget);
    await tester.tap(find.text('Chapter 439'));
    expect(selected, 439);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Long titles and larger text on compact screens: $brightness', (
      tester,
    ) async {
      const work = WorkEntity(
        id: 411,
        title: 'The stories that we saved for another rainy afternoon',
        nchapters: 52,
        fandoms: ['Long fandom name'],
      );
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forBrightness(brightness),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
              child: Builder(
                builder: (context) => SizedBox(
                  width: 320,
                  child: ListView(
                    children: [
                      ContinueReadingCard(
                        workId: work.id,
                        workTitle: work.title,
                        chapterNumber: 21,
                        lastReadAt: DateTime.now(),
                        featured: true,
                        onRemove: () {},
                        onTap: () => opened = true,
                      ),
                      SizedBox(
                        height: RailMetrics.cardHeight(context),
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: const [WorkRailCard(work: work)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BookArt), findsNWidgets(2));
      await tester.tap(find.text('Resume'));
      expect(opened, isTrue);
    });
  }

  testWidgets('Download options respect reduced motion', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: DownloadOptions(
              settings: SettingsEntity(),
              originalLanguage: 'English',
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Translated'));
    await tester.pump();
    expect(find.text('Translation language'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Translation language'),
        matching: find.byType(AnimatedSize),
      ),
      findsNothing,
    );
  });
}
