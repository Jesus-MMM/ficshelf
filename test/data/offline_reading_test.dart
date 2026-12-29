import 'package:ao3_client/ao3.dart' as ao3;
import 'dart:async';
import 'dart:io';
import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/data/database/app_database.dart';
import 'package:ficshelf/data/database/hive_adapters.dart';
import 'package:ficshelf/data/datasources/remote/ao3_remote_datasource.dart';
import 'package:ficshelf/data/datasources/remote/translation_remote_datasource.dart';
import 'package:ficshelf/data/models/chapter_model.dart';
import 'package:ficshelf/data/models/download_model.dart';
import 'package:ficshelf/data/models/settings_model.dart';
import 'package:ficshelf/data/models/work_model.dart';
import 'package:ficshelf/data/repositories/download_repository_impl.dart';
import 'package:ficshelf/data/repositories/translation_repository_impl.dart';
import 'package:ficshelf/data/repositories/work_repository_impl.dart';
import 'package:ficshelf/domain/entities/translation_entity.dart';
import 'package:ficshelf/domain/repositories/search_repository.dart';
import 'package:ficshelf/presentation/pages/search/search_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'translation_remote_datasource_test.dart' show fakeGoogle;

class _Source extends Ao3RemoteDataSource {
  int requests = 0;
  Completer<void>? waiting;
  final started = Completer<void>();
  @override
  Future<WorkModel> fetchWork(int workId) async {
    requests++;
    return WorkModel(id: workId, nchapters: 1, title: 'Offline');
  }

  @override
  Future<ChapterModel> fetchChapter(int workId, int chapterNumber) async {
    requests++;
    if (!started.isCompleted) started.complete();
    await waiting?.future;
    return ChapterModel(
      workId: workId,
      number: chapterNumber,
      text: '<p>Chapter $chapterNumber</p>',
      loaded: true,
    );
  }
}

class _Translations extends TranslationRemoteDataSource {
  int calls = 0;
  @override
  Future<TranslatedChapter> translateChapter({
    required int chapterNumber,
    required String html,
    required TranslationConfig config,
  }) async {
    calls++;
    return TranslatedChapter(
      chapterNumber: chapterNumber,
      html: 'Hola',
      sourceLanguage: 'en',
      targetLanguage: config.targetLanguage,
      provider: config.provider,
    );
  }
}

void main() {
  late AppDatabase db;
  late Directory folder;
  late _Source source;
  late DownloadRepositoryImpl downloads;
  var wifi = true;
  TranslationRemoteDataSource translator = _Translations();
  Future<void> open() async {
    db = AppDatabase();
    db.worksBox = await Hive.openBox<WorkModel>('works');
    db.chaptersBox = await Hive.openLazyBox<ChapterModel>('chapters');
    db.settingsBox = await Hive.openBox<AppSettings>('settings');
    db.local = await Hive.openBox('local');
    db.translations = await Hive.openLazyBox<Map>('translations');
    db.sizes = await Hive.openBox<int>('sizes');
    db.downloadsBox = await Hive.openBox<DownloadModel>('downloads');
    downloads = DownloadRepositoryImpl(
      remoteDataSource: source,
      database: db,
      hasWifi: () async => wifi,
      translator: translator,
      configFor: (language) async => TranslationConfig(
        provider: TranslationProvider.google,
        sourceLanguage: 'en',
        targetLanguage: language,
      ),
    );
  }

  test('work details expose the author, category and first chapter', () async {
    final work = ao3.Work(42);
    await work.reload(
      shouldLoadChapters: false,
      html: '''<h3 class="byline heading"><a rel="author">Writer</a></h3>
    <dl><dd class="category tags"><ul><li><a>Gen</a></li></ul></dd></dl>
    <div id="chapters"><div role="article"><p>Saved</p></div></div>''',
    );
    expect(work.authors.single.username, 'Writer');
    expect(work.categories, ['Gen']);
    expect(work.firstChapterHtml, '<p>Saved</p>');
  });
  setUpAll(() {
    Hive.registerAdapter(WorkModelAdapter());
    Hive.registerAdapter(ChapterModelAdapter());
    Hive.registerAdapter(DownloadModelAdapter());
    Hive.registerAdapter(AppSettingsAdapter());
  });
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('ao3_offline');
    Hive.init(folder.path);
    wifi = true;
    translator = _Translations();
    source = _Source();
    await open();
  });
  tearDown(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });
  test(
    'download survives restart and cache clear, deletion frees the chapters',
    () async {
      expect(await downloads.downloadWork(42), isA<Success<void>>());
      await db.storeChapter(
        ChapterModel(workId: 7, number: 1, text: 'temporary'),
      );
      await Hive.close();
      await open();
      await db.clearCache();
      expect(db.chaptersBox.keys, ['42:1']);
      expect(db.downloadsBox.get('work:42')!.status, DownloadStatus.completed);
      final repo = WorkRepositoryImpl(remoteDataSource: source, database: db);
      expect(
        (await repo.getWork(42)).when((w) => w.title, (_) => null),
        'Offline',
      );
      expect(
        (await repo.getChapter(42, 1)).when((c) => c.text, (_) => null),
        '<p>Chapter 1</p>',
      );
      expect(source.requests, 2);
      await downloads.deleteDownload('work:42');
      expect(db.chaptersBox.isEmpty, isTrue);
      expect(db.sizes.isEmpty, isTrue);
    },
  );
  test(
    'translated editions share originals, persist and delete independently',
    () async {
      await downloads.downloadWork(42);
      for (final language in ['es', 'fr']) {
        expect(
          await downloads.downloadWork(42, targetLanguage: language),
          isA<Success<void>>(),
        );
      }
      expect(source.requests, 2);
      expect((translator as _Translations).calls, 2);
      await Hive.close();
      await open();
      await db.clearCache();
      expect(db.downloadsBox.get('offline:42:es')!.targetLanguage, 'es');
      expect((await db.offlineChapter(42, 'es', 1))!['html'], 'Hola');
      await downloads.deleteDownload('work:42');
      await downloads.deleteDownload('offline:42:es');
      expect(await db.offlineChapter(42, 'es', 1), isNull);
      expect(await db.offlineChapter(42, 'fr', 1), isNotNull);
      expect(db.chaptersBox.containsKey('42:1'), isTrue);
      await downloads.deleteDownload('offline:42:fr');
      expect(db.chaptersBox.isEmpty, isTrue);
    },
  );

  test(
    'translation failure does not mark original as translated; retry keeps language',
    () async {
      translator = TranslationRemoteDataSource(
        http: fakeGoogle(failStatusAt: 1),
        beforeBatch: () async {},
      );
      await open();
      expect(
        await downloads.downloadWork(9, targetLanguage: 'es'),
        isA<Failure<void>>(),
      );
      expect(await db.offlineChapter(9, 'es', 1), isNull);
      expect(
        db.downloadsBox.get('offline:9:es')!.status,
        DownloadStatus.failed,
      );
      translator = _Translations();
      await open();
      expect(
        await downloads.resumeDownload('offline:9:es'),
        isA<Success<void>>(),
      );
      expect((await db.offlineChapter(9, 'es', 1))!['html'], 'Hola');
      expect(source.requests, 2);
    },
  );

  test('Wi-Fi only blocks network and retry reuses cached chapters', () async {
    wifi = false;
    expect(await downloads.downloadWork(42), isA<Failure<void>>());
    expect(source.requests, 0);
    await Hive.close();
    await open();
    expect(db.downloadsBox.get('work:42')!.failureReason, 'Wi-Fi required');
    wifi = true;
    await db.storeChapter(ChapterModel(workId: 42, number: 1, text: 'saved'));
    expect(await downloads.resumeDownload('work:42'), isA<Success<void>>());
    expect(db.downloadsBox.get('work:42')!.failureReason, isNull);
    expect(source.requests, 1);
    expect(db.downloadsBox.length, 1);
  });
  test('paused jobs cannot overwrite resumed downloads', () async {
    source.waiting = Completer<void>();
    final pending = downloads.downloadWork(9);
    await source.started.future;
    await downloads.pauseDownload('work:9');
    final resumed = downloads.resumeDownload('work:9');
    source.waiting!.complete();
    await Future.wait([pending, resumed]);
    expect(db.downloadsBox.get('work:9')!.status, DownloadStatus.completed);
    expect(db.chaptersBox.length, 1);
  });
  test('translation cache survives restart and detects edits', () async {
    final translator = _Translations();
    Future<void> translate(String html) async {
      final repo = TranslationRepositoryImpl(
        remoteDataSource: translator,
        database: db,
      );
      final result = await repo.translateChapter(
        chapterNumber: 1,
        html: html,
        config: TranslationConfig(
          provider: TranslationProvider.values.first,
          sourceLanguage: 'en',
          targetLanguage: 'es',
        ),
      );
      expect(result, isA<Success<TranslatedChapter>>());
    }

    await translate('Hello');
    await Hive.close();
    await open();
    await translate('Hello');
    expect(translator.calls, 1);
    await translate('Updated');
    expect(translator.calls, 2);
  });
  test('saved filters retain all fields and restart on page one', () {
    const filters = SearchFilters(
      title: 'Test',
      author: 'Author',
      language: 'es',
      excludedTags: 'A & B',
      category: 21,
      page: 4,
    );
    final copy = SearchFilters.fromMap(filters.toMap());
    expect(copy.advanced, filters.advanced);
    expect(copy.page, 1);
  });
  test('only AO3 work links open details', () {
    expect(
      ao3WorkId('https://archiveofourown.org/works/42/chapters/123?x=1'),
      42,
    );
    expect(ao3WorkId('https://example.org/works/42'), isNull);
  });
}
