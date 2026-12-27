import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import '../models/work_model.dart';
import '../models/chapter_model.dart';
import '../models/user_model.dart';
import '../models/reading_history_model.dart';
import '../models/search_history_model.dart';
import '../models/bookmark_model.dart';
import '../models/download_model.dart';
import '../models/library_item.dart';
import '../models/settings_model.dart';
import 'hive_adapters.dart';

class AppDatabase {
  static const String _worksBox = 'works';
  static const String _chaptersBox = 'chapters';
  static const String _usersBox = 'users';
  static const String _readingHistoryBox = 'reading_history';
  static const String _searchHistoryBox = 'search_history';
  static const String _bookmarksBox = 'bookmarks';
  static const String _downloadsBox = 'downloads';
  static const String _libraryBox = 'library';
  static const String _settingsBox = 'settings';

  late Box<WorkModel> worksBox;
  late LazyBox<ChapterModel> chaptersBox;
  late LazyBox<Map> translations;
  late Box<dynamic> local;
  late Box<int> sizes;

  static String chapterKey(int workId, int number) => '$workId:$number';
  static String downloadKey(int id, String? language) =>
      language == null ? 'work:$id' : 'offline:$id:$language';
  bool pinned(int id) =>
      downloadsBox.containsKey('work:$id') ||
      downloadsBox.keys.any((key) => key.toString().startsWith('offline:$id:'));
  Future<Map?> offlineChapter(int id, String language, int number) =>
      translations.get('${downloadKey(id, language)}:$number');
  Future<void> removeEdition(String id) async {
    if (!id.startsWith('offline:')) return;
    await translations.deleteAll(
      translations.keys.where((k) => k.toString().startsWith('$id:')).toList(),
    );
  }

  Future<void> storeChapter(ChapterModel chapter) async {
    final key = chapterKey(chapter.workId, chapter.number);
    if (chapter.text?.trim().isNotEmpty != true) {
      throw StateError('Empty chapter');
    }
    await chaptersBox.put(key, chapter);
    await recordSize(key, chapter.text!.length * 2);
  }

  Future<void> recordSize(String key, int bytes) async {
    await sizes.put(key, bytes);
    await local.put('age:$key', DateTime.now().microsecondsSinceEpoch);
    await trimCache();
  }

  Future<void> trimCache() async {
    final limit =
        (settingsBox.get('app_settings')?.cacheSizeLimit ?? 500) * 1024 * 1024;
    final keys = sizes.keys
        .cast<String>()
        .where(
          (key) =>
              key.startsWith('tr:') || !pinned(int.parse(key.split(':').first)),
        )
        .toList();
    var bytes = keys.fold<int>(0, (sum, key) => sum + (sizes.get(key) ?? 0));
    if (bytes <= limit) return;
    keys.sort(
      (a, b) => (local.get('age:$a', defaultValue: 0) as int).compareTo(
        local.get('age:$b', defaultValue: 0) as int,
      ),
    );
    for (final key in keys) {
      await local.delete('age:$key');
      bytes -= sizes.get(key) ?? 0;
      if (key.startsWith('tr:')) {
        await translations.delete(key);
      } else {
        await chaptersBox.delete(key);
      }
      await sizes.delete(key);
      if (bytes <= limit) break;
    }
  }

  Future<void> removeWork(int id) async {
    if (pinned(id)) return;
    final keys = chaptersBox.keys
        .where((k) => k.toString().startsWith('$id:'))
        .toList();
    await chaptersBox.deleteAll(keys);
    await sizes.deleteAll(keys);
    await local.deleteAll(keys.map((k) => 'age:$k'));
    await worksBox.delete(id);
  }

  late Box<UserModel> usersBox;
  late Box<ReadingHistoryModel> readingHistoryBox;
  late Box<SearchHistoryModel> searchHistoryBox;
  late Box<BookmarkModel> bookmarksBox;
  late Box<DownloadModel> downloadsBox;
  late Box<LibraryItem> libraryBox;
  late Box<AppSettings> settingsBox;

  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    final dir = await getApplicationDocumentsDirectory();
    await Hive.initFlutter(dir.path);

    Hive.registerAdapter(WorkModelAdapter());
    Hive.registerAdapter(ChapterModelAdapter());
    Hive.registerAdapter(UserModelAdapter());
    Hive.registerAdapter(ReadingHistoryModelAdapter());
    Hive.registerAdapter(SearchHistoryModelAdapter());
    Hive.registerAdapter(BookmarkModelAdapter());
    Hive.registerAdapter(DownloadModelAdapter());
    Hive.registerAdapter(LibraryItemAdapter());
    Hive.registerAdapter(AppSettingsAdapter());
    Hive.registerAdapter(DownloadStatusAdapter());
    Hive.registerAdapter(ShelfTypeAdapter());
    Hive.registerAdapter(ThemeModeAdapter());

    worksBox = await Hive.openBox<WorkModel>(_worksBox);
    chaptersBox = await Hive.openLazyBox<ChapterModel>(_chaptersBox);
    usersBox = await Hive.openBox<UserModel>(_usersBox);
    readingHistoryBox = await Hive.openBox<ReadingHistoryModel>(
      _readingHistoryBox,
    );
    searchHistoryBox = await Hive.openBox<SearchHistoryModel>(
      _searchHistoryBox,
    );
    bookmarksBox = await Hive.openBox<BookmarkModel>(_bookmarksBox);
    downloadsBox = await Hive.openBox<DownloadModel>(_downloadsBox);
    libraryBox = await Hive.openBox<LibraryItem>(_libraryBox);
    settingsBox = await Hive.openBox<AppSettings>(_settingsBox);
    translations = await Hive.openLazyBox<Map>('translations');
    sizes = await Hive.openBox<int>('cache_sizes');
    local = await Hive.openBox<dynamic>('local_reader');
    for (final item in downloadsBox.values.toList()) {
      if (item.status == DownloadStatus.downloading ||
          item.status == DownloadStatus.pending) {
        await downloadsBox.put(
          item.id,
          item.copyWith(status: DownloadStatus.paused),
        );
      }
    }

    _initialized = true;
    debugPrint('AppDatabase initialized successfully');
  }

  Map<String, dynamic> getStats() {
    return {
      'works': worksBox.length,
      'chapters': chaptersBox.length,
      'users': usersBox.length,
      'readingHistory': readingHistoryBox.length,
      'searchHistory': searchHistoryBox.length,
      'bookmarks': bookmarksBox.length,
      'downloads': downloadsBox.length,
      'libraryItems': libraryBox.length,
    };
  }

  Future<void> close() async {
    await Hive.close();
  }

  Future<void> clearAll() async {
    await worksBox.clear();
    await chaptersBox.clear();
    await local.clear();
    await translations.clear();
    await sizes.clear();
    await usersBox.clear();
    await readingHistoryBox.clear();
    await searchHistoryBox.clear();
    await bookmarksBox.clear();
    await downloadsBox.clear();
    await libraryBox.clear();
    await settingsBox.clear();
    await secureStorage.deleteAll();
  }

  Future<void> clearCache() async {
    await worksBox.deleteAll(
      worksBox.keys.where((id) => id is! int || !pinned(id)).toList(),
    );
    final keys = chaptersBox.keys
        .where(
          (k) => !pinned(int.tryParse(k.toString().split(':').first) ?? -1),
        )
        .toList();
    await chaptersBox.deleteAll(keys);
    await translations.deleteAll(
      translations.keys
          .where((k) => !k.toString().startsWith('offline:'))
          .toList(),
    );
    await local.deleteAll(
      local.keys.where((k) => k.toString().startsWith('age:')).toList(),
    );
    await sizes.deleteAll(
      sizes.keys.where((k) => !chaptersBox.containsKey(k)).toList(),
    );
  }

  Future<void> clearHistory() async {
    await readingHistoryBox.clear();
    await searchHistoryBox.clear();
  }
}
