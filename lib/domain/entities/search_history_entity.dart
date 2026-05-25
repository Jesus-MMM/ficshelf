class SearchHistoryEntity {
  final String id;
  final String query;
  final Map<String, dynamic>? filters;
  final DateTime timestamp;
  final int resultCount;

  const SearchHistoryEntity({
    required this.id,
    required this.query,
    this.filters,
    required this.timestamp,
    this.resultCount = 0,
  });
}
