class ApiConstants {
  ApiConstants._();

  static const int rateLimitRequests = 5;
  static const int rateLimitWindowMs = 2000;
  static const int maxConcurrentRequests = 3;

  static const String defaultSortBy = 'kudos';
  static const String defaultSortOrder = 'desc';

  static const int minWordCount = 0;
  static const int maxWordCount = 1000000;
}
