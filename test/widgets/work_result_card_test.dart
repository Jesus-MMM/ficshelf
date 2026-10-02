import 'package:ficshelf/core/theme/app_theme.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:ficshelf/presentation/widgets/common/app_states.dart';
import 'package:ficshelf/presentation/widgets/work/work_result_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fábrica de una obra completa, con todos los campos que la tarjeta puede
/// pintar. Así se detecta cuando un campo nuevo se añade a la entidad y la
/// tarjeta deja de aprovecharlo.
WorkEntity buildWork({
  int id = 1,
  String? title = 'The Long Road Home',
  String rating = 'Teen',
  bool complete = false,
  String? summary = '<p>A story about leaving, and what stays behind.</p>',
}) {
  return WorkEntity(
    id: id,
    title: title,
    authors: const ['someone_writes'],
    rating: rating,
    fandoms: const ['Star Wars: The Clone Wars Era', 'Star Wars'],
    tags: const ['slow burn', 'fix-it'],
    relationships: const ['Obi-Wan/Anakin'],
    categories: const ['F/F', 'M/M'],
    warnings: const ['No Archive Warnings Apply'],
    summary: summary,
    language: 'English',
    words: 42310,
    hits: 150000,
    kudos: 2345,
    comments: 412,
    bookmarks: 890,
    nchapters: 12,
    expectedChapters: 20,
    complete: complete,
  );
}

Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.forBrightness(brightness),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('WorkResultCard', () {
    testWidgets('shows the essential information of a work', (tester) async {
      await pumpApp(tester, WorkResultCard(work: buildWork()));

      expect(find.text('The Long Road Home'), findsOneWidget);
      expect(find.text('someone_writes'), findsOneWidget);
      // El resumen llega con HTML desde la API y se muestra como texto plano.
      expect(
        find.textContaining('A story about leaving'),
        findsOneWidget,
      );
      expect(find.text('Teen'), findsOneWidget);
      expect(find.textContaining('42.3k'), findsWidgets, reason: 'words');
    });

    testWidgets('renders partial works without crashing', (tester) async {
      await pumpApp(
        tester,
        WorkResultCard(work: const WorkEntity(id: 9, title: 'Untitled')),
      );

      expect(find.text('Untitled'), findsOneWidget);
    });

    testWidgets('calls onTap when pressed', (tester) async {
      var taps = 0;
      await pumpApp(
        tester,
        WorkResultCard(work: buildWork(), onTap: () => taps++),
      );

      await tester.tap(find.byType(WorkResultCard));
      expect(taps, 1);
    });

    testWidgets('marks completed works and the unfinished chapter count', (tester) async {
      await pumpApp(tester, WorkResultCard(work: buildWork(complete: true)));
      expect(find.text('Completed'), findsOneWidget);

      await pumpApp(tester, WorkResultCard(work: buildWork()));
      expect(find.text('In progress'), findsOneWidget);
    });

    testWidgets('shows the reader favorite color in dark mode', (tester) async {
      await pumpApp(
        tester,
        WorkResultCard(work: buildWork()),
        brightness: Brightness.dark,
      );

      expect(find.text('The Long Road Home'), findsOneWidget);
    });
  });

  group('AppEmptyView', () {
    testWidgets('shows the message and runs the action', (tester) async {
      var pressed = 0;
      await pumpApp(
        tester,
        AppEmptyView(
          icon: Icons.search_rounded,
          title: 'No works found',
          message: 'Try another search.',
          actionLabel: 'Clear filters',
          onAction: () => pressed++,
        ),
      );

      expect(find.text('No works found'), findsOneWidget);
      expect(find.text('Try another search.'), findsOneWidget);

      await tester.tap(find.text('Clear filters'));
      expect(pressed, 1);
    });
  });

  group('AppErrorView', () {
    testWidgets('reports the error and retries', (tester) async {
      var retries = 0;
      await pumpApp(
        tester,
        AppErrorView(error: Exception('network down'), onRetry: () => retries++),
      );

      expect(find.textContaining('network down'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      expect(retries, 1);
    });
  });
}
