import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chapter_entity.dart';
import '../../domain/entities/work_entity.dart';
import '../../core/errors/result.dart';
import '../providers/work_provider.dart';

class ReaderState {
  final int workId;
  final int currentChapter;
  final int totalChapters;
  final List<AsyncValue<ChapterEntity>> chapters;
  final double scrollPosition;
  final bool isLoading;
  final bool showSettings;
  final String? error;

  const ReaderState({
    required this.workId,
    this.currentChapter = 1,
    this.totalChapters = 1,
    this.chapters = const [],
    this.scrollPosition = 0,
    this.isLoading = false,
    this.showSettings = false,
    this.error,
  });

  ReaderState copyWith({
    int? workId,
    int? currentChapter,
    int? totalChapters,
    List<AsyncValue<ChapterEntity>>? chapters,
    double? scrollPosition,
    bool? isLoading,
    bool? showSettings,
    bool clearError = false,
    String? error,
  }) =>
      ReaderState(
        workId: workId ?? this.workId,
        currentChapter: currentChapter ?? this.currentChapter,
        totalChapters: totalChapters ?? this.totalChapters,
        chapters: chapters ?? this.chapters,
        scrollPosition: scrollPosition ?? this.scrollPosition,
        isLoading: isLoading ?? this.isLoading,
        showSettings: showSettings ?? this.showSettings,
        error: clearError ? null : (error ?? this.error),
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
    state = state.copyWith(isLoading: true, currentChapter: chapterNumber, clearError: true);
    final repo = _ref.read(workRepositoryProvider);
    final chapterResult = await repo.getChapter(state.workId, chapterNumber);
    if (chapterResult is Success<ChapterEntity>) {
      final chapter = chapterResult.data;
      final newChapters = List<AsyncValue<ChapterEntity>>.from(state.chapters);
      final existingIdx = newChapters.indexWhere(
        (c) => c.valueOrNull?.number == chapterNumber,
      );
      final entry = AsyncValue.data(chapter);
      if (existingIdx >= 0) {
        newChapters[existingIdx] = entry;
      } else {
        newChapters.add(entry);
      }
      final workResult = await repo.getWork(state.workId);
      final totalChapters = workResult is Success<WorkEntity>
          ? workResult.data.nchapters
          : state.totalChapters;
      state = state.copyWith(
        isLoading: false,
        chapters: newChapters,
        totalChapters: totalChapters,
        clearError: true,
      );
    } else {
      final errMsg = (chapterResult as Failure).error.message;
      state = state.copyWith(isLoading: false, error: errMsg);
    }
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
