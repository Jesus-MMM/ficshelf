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
  late Box<ChapterModel> chaptersBox;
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

    try {
      worksBox = await Hive.openBox<WorkModel>(_worksBox);
      chaptersBox = await Hive.openBox<ChapterModel>(_chaptersBox);
      usersBox = await Hive.openBox<UserModel>(_usersBox);
      readingHistoryBox = await Hive.openBox<ReadingHistoryModel>(_readingHistoryBox);
      searchHistoryBox = await Hive.openBox<SearchHistoryModel>(_searchHistoryBox);
      bookmarksBox = await Hive.openBox<BookmarkModel>(_bookmarksBox);
      downloadsBox = await Hive.openBox<DownloadModel>(_downloadsBox);
      libraryBox = await Hive.openBox<LibraryItem>(_libraryBox);
      settingsBox = await Hive.openBox<AppSettings>(_settingsBox);
    } catch (e) {
      debugPrint('Failed to open Hive boxes: $e, deleting corrupted data');
      await Hive.deleteBoxFromDisk(_worksBox);
      await Hive.deleteBoxFromDisk(_chaptersBox);
      await Hive.deleteBoxFromDisk(_usersBox);
      await Hive.deleteBoxFromDisk(_readingHistoryBox);
      await Hive.deleteBoxFromDisk(_searchHistoryBox);
      await Hive.deleteBoxFromDisk(_bookmarksBox);
      await Hive.deleteBoxFromDisk(_downloadsBox);
      await Hive.deleteBoxFromDisk(_libraryBox);
      await Hive.deleteBoxFromDisk(_settingsBox);
      worksBox = await Hive.openBox<WorkModel>(_worksBox);
      chaptersBox = await Hive.openBox<ChapterModel>(_chaptersBox);
      usersBox = await Hive.openBox<UserModel>(_usersBox);
      readingHistoryBox = await Hive.openBox<ReadingHistoryModel>(_readingHistoryBox);
      searchHistoryBox = await Hive.openBox<SearchHistoryModel>(_searchHistoryBox);
      bookmarksBox = await Hive.openBox<BookmarkModel>(_bookmarksBox);
      downloadsBox = await Hive.openBox<DownloadModel>(_downloadsBox);
      libraryBox = await Hive.openBox<LibraryItem>(_libraryBox);
      settingsBox = await Hive.openBox<AppSettings>(_settingsBox);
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
    await worksBox.clear();
    await chaptersBox.clear();
  }

  Future<void> clearHistory() async {
    await readingHistoryBox.clear();
    await searchHistoryBox.clear();
  }
}
