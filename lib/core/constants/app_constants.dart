class AppConstants {
  AppConstants._();

  static const String appName = 'FicShelf';
  static const String appVersion = '1.0.0';
  static const String appDescription = 'Unofficial reader for Archive of Our Own';

  static const int connectTimeout = 30000;
  static const int receiveTimeout = 60000;
  static const int maxRetries = 3;

  static const int searchDebounceMs = 300;
  static const int maxSearchHistory = 50;
  static const int maxReadingHistory = 200;
  static const int maxDownloadQueue = 10;
  static const int maxCacheSize = 500;

  static const int chapterPreloadCount = 3;
  static const int searchResultsPerPage = 20;
  static const int maxRecentWorks = 20;

  static const String dateFormat = 'dd MMM yyyy';
  static const String dateTimeFormat = 'dd MMM yyyy HH:mm';
}
