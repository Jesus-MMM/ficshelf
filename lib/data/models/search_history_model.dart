class SearchHistoryModel {
  final String id;
  final String query;
  final Map<String, dynamic>? filters;
  final DateTime timestamp;
  final int resultCount;

  SearchHistoryModel({
    required this.id,
    required this.query,
    this.filters,
    DateTime? timestamp,
    this.resultCount = 0,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'query': query,
        'filters': filters,
        'timestamp': timestamp.toIso8601String(),
        'resultCount': resultCount,
      };

  factory SearchHistoryModel.fromJson(Map<String, dynamic> json) => SearchHistoryModel(
        id: json['id'] as String,
        query: json['query'] as String,
        filters: json['filters'] as Map<String, dynamic>?,
        timestamp: json['timestamp'] != null ? DateTime.parse(json['timestamp'] as String) : null,
        resultCount: json['resultCount'] as int? ?? 0,
      );
}
