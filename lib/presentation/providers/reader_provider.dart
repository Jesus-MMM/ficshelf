import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chapter_entity.dart';
import '../providers/work_provider.dart';

class ReaderState {
  final int workId;
  final int currentChapter;
  final int totalChapters;
  final List<AsyncValue<ChapterEntity>> chapters;
  final double scrollPosition;
  final bool isLoading;
  final bool showSettings;

  const ReaderState({
    required this.workId,
    this.currentChapter = 1,
    this.totalChapters = 1,
    this.chapters = const [],
    this.scrollPosition = 0,
    this.isLoading = false,
    this.showSettings = false,
  });

  ReaderState copyWith({
    int? workId,
    int? currentChapter,
    int? totalChapters,
    List<AsyncValue<ChapterEntity>>? chapters,
    double? scrollPosition,
    bool? isLoading,
    bool? showSettings,
  }) =>
      ReaderState(
        workId: workId ?? this.workId,
        currentChapter: currentChapter ?? this.currentChapter,
        totalChapters: totalChapters ?? this.totalChapters,
        chapters: chapters ?? this.chapters,
        scrollPosition: scrollPosition ?? this.scrollPosition,
        isLoading: isLoading ?? this.isLoading,
        showSettings: showSettings ?? this.showSettings,
      );
}

final readerProvider = StateNotifierProvider.family<ReaderNotifier, ReaderState, int>(
  (ref, workId) {
    return ReaderNotifier(ref, workId);
  },
);

class ReaderNotifier extends StateNotifier<ReaderState> {
  final Ref _ref;

  ReaderNotifier(this._ref, int workId) : super(ReaderState(workId: workId));

  Future<void> loadChapter(int chapterNumber) async {
    state = state.copyWith(isLoading: true, currentChapter: chapterNumber);
    final repo = _ref.read(workRepositoryProvider);
    final result = await repo.getChapter(state.workId, chapterNumber);
    result.when(
      (_) => state = state.copyWith(isLoading: false),
      (_) => state = state.copyWith(isLoading: false),
    );
  }

  void nextChapter() {
    if (state.currentChapter < state.totalChapters) {
      loadChapter(state.currentChapter + 1);
    }
  }

  void previousChapter() {
    if (state.currentChapter > 1) {
      loadChapter(state.currentChapter - 1);
    }
  }

  void setScrollPosition(double position) {
    state = state.copyWith(scrollPosition: position);
  }

  void toggleSettings() {
    state = state.copyWith(showSettings: !state.showSettings);
  }
}
