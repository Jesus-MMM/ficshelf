import 'dart:developer' as dev;
import 'dart:typed_data';
import 'package:ao3/ao3.dart' as ao3;
import '../../models/work_model.dart';
import '../../models/chapter_model.dart';
import '../../../core/errors/exceptions.dart';

class Ao3RemoteDataSource {
  ao3.GuestSession? _session;
  ao3.Session? _authSession;

  bool get isAuthenticated => _authSession?.isAuthed ?? false;
  String? get currentUsername => _authSession?.username;
  ao3.GuestSession? get session => _authSession ?? _session;

  Future<void> initialize() async {
    _session = ao3.GuestSession();
  }

  Future<bool> login(String username, String password) async {
    try {
      _authSession = ao3.Session(username, password);
      await _authSession!.authenticate();
      return _authSession!.isAuthed;
    } on ao3.LoginError catch (e) {
      throw AuthException(e.message, code: 'LOGIN_FAILED');
    } catch (e) {
      throw NetworkException('Failed to login: $e', code: 'LOGIN_ERROR');
    }
  }

  Future<void> logout() async {
    _authSession?.dispose();
    _authSession = null;
    _session = ao3.GuestSession();
  }

  Future<void> setSessionFromCookies(String cookieJar) async {
    _session = ao3.GuestSession();
  }

  Future<WorkModel> fetchWork(int workId) async {
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      return _mapWorkToModel(work);
    } catch (e) {
      throw NetworkException('Failed to fetch work $workId: $e', code: 'FETCH_WORK_ERROR');
    }
  }

  Future<ChapterModel> fetchChapter(int workId, int chapterNumber) async {
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      final chapter = await work.getChapter(chapterNumber);
      return ChapterModel(
        id: chapter.id,
        workId: workId,
        number: chapter.number,
        title: chapter.title,
        text: chapter.text,
        summary: chapter.summary,
        startNotes: chapter.startNotes,
        endNotes: chapter.endNotes,
        words: chapter.words,
        url: chapter.url,
        loaded: chapter.loaded,
      );
    } catch (e) {
      throw NetworkException(
        'Failed to fetch chapter $chapterNumber of work $workId: $e',
        code: 'FETCH_CHAPTER_ERROR',
      );
    }
  }

  Future<Map<String, dynamic>> searchWorks({
    String? anyField,
    String? title,
    String? author,
    String? fandoms,
    String? characters,
    String? relationships,
    String? tags,
    String? language,
    int? rating,
    bool? completionStatus,
    int? minWords,
    int? maxWords,
    int? minHits,
    int? maxHits,
    int? minKudos,
    int? maxKudos,
    int? minBookmarks,
    int? maxBookmarks,
    int? minComments,
    int? maxComments,
    String sortColumn = 'kudos',
    String sortDirection = 'desc',
    int page = 1,
  }) async {
    try {
      dev.log('[AO3 Search] Parameters: anyField="$anyField", title="$title", '
          'author="$author", fandoms="$fandoms", characters="$characters", '
          'relationships="$relationships", tags="$tags", language="$language", '
          'rating=$rating, completionStatus=$completionStatus, '
          'minWords=$minWords, maxWords=$maxWords, minHits=$minHits, maxHits=$maxHits, '
          'minKudos=$minKudos, maxKudos=$maxKudos, '
          'sortColumn=$sortColumn, sortDirection=$sortDirection, page=$page',
          name: 'ao3.debug');

      final search = ao3.Search(
        anyField: anyField ?? '',
        title: title ?? '',
        author: author ?? '',
        singleChapter: false,
        wordCount: minWords != null || maxWords != null
            ? ao3.Constraint(lowerBound: minWords ?? 0, upperBound: maxWords)
            : null,
        language: language ?? '',
        fandoms: fandoms ?? '',
        rating: rating,
        hits: minHits != null || maxHits != null
            ? ao3.Constraint(lowerBound: minHits ?? 0, upperBound: maxHits)
            : null,
        kudos: minKudos != null || maxKudos != null
            ? ao3.Constraint(lowerBound: minKudos ?? 0, upperBound: maxKudos)
            : null,
        crossovers: null,
        bookmarks: minBookmarks != null || maxBookmarks != null
            ? ao3.Constraint(lowerBound: minBookmarks ?? 0, upperBound: maxBookmarks)
            : null,
        excludedTags: '',
        comments: minComments != null || maxComments != null
            ? ao3.Constraint(lowerBound: minComments ?? 0, upperBound: maxComments)
            : null,
        completionStatus: completionStatus,
        page: page,
        sortColumn: sortColumn,
        sortDirection: sortDirection,
        revisedAt: '',
        characters: characters ?? '',
        relationships: relationships ?? '',
        tags: tags ?? '',
        session: session,
      );
      await search.update();
      dev.log('[AO3 Search] Response: totalResults=${search.totalResults}, '
          'pages=${search.pages}, resultsCount=${search.results.length}, '
          'firstResultTitle="${search.results.isNotEmpty ? search.results.first.title : 'N/A'}"',
          name: 'ao3.debug');
      return {
        'results': search.results.map((work) => _mapWorkToModel(work)).toList(),
        'totalResults': search.totalResults,
        'pages': search.pages,
      };
    } on NetworkException {
      rethrow;
    } catch (e) {
      final msg = e.toString().contains('No results found')
          ? 'No results found'
          : e.toString().contains('cf-browser-verification')
              ? 'AO3 blocked the request. Please open archiveofourown.org in your browser once, then search again.'
              : 'Search failed. Try again later.';
      dev.log('[AO3 Search] ERROR: $e', name: 'ao3.debug');
      throw NetworkException(msg, code: 'SEARCH_ERROR');
    }
  }

  Future<List<Map<String, String>>> autocompleteFandom(String query) async {
    try {
      return await ao3.searchFandom(query);
    } catch (e) {
      throw NetworkException('Fandom search failed: $e', code: 'FANDOM_SEARCH_ERROR');
    }
  }

  Future<List<Map<String, String>>> autocompleteTags(String query) async {
    try {
      return await ao3.searchTags(query);
    } catch (e) {
      throw NetworkException('Tag search failed: $e', code: 'TAG_SEARCH_ERROR');
    }
  }

  Future<List<Map<String, String>>> autocompleteRelationship(String query) async {
    try {
      return await ao3.searchRelationship(query);
    } catch (e) {
      throw NetworkException('Relationship search failed: $e', code: 'RELATIONSHIP_SEARCH_ERROR');
    }
  }

  Future<void> leaveKudos(int workId) async {
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.leaveKudos();
    } catch (e) {
      throw NetworkException('Failed to leave kudos: $e', code: 'KUDOS_ERROR');
    }
  }

  Future<void> bookmarkWork(int workId, {String? notes, bool private = false, bool recommend = false}) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to bookmark');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.bookmark(notes: notes ?? '', private: private, recommend: recommend);
    } catch (e) {
      throw NetworkException('Failed to bookmark: $e', code: 'BOOKMARK_ERROR');
    }
  }

  Future<void> deleteBookmark(int workId) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to delete bookmark');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.deleteBookmark();
    } catch (e) {
      throw NetworkException('Failed to delete bookmark: $e', code: 'DELETE_BOOKMARK_ERROR');
    }
  }

  Future<void> subscribeToWork(int workId) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to subscribe');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.subscribe();
    } catch (e) {
      throw NetworkException('Failed to subscribe: $e', code: 'SUBSCRIBE_ERROR');
    }
  }

  Future<void> unsubscribeFromWork(int workId) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to unsubscribe');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.unsubscribe();
    } catch (e) {
      throw NetworkException('Failed to unsubscribe: $e', code: 'UNSUBSCRIBE_ERROR');
    }
  }

  Future<List<WorkModel>> getBookmarks({int page = 1}) async {
    if (!isAuthenticated) throw AuthException('Must be logged in');
    try {
      final bookmarks = await _authSession!.getBookmarks(page: page, session: session);
      return bookmarks.map((work) => _mapWorkToModel(work)).toList();
    } catch (e) {
      throw NetworkException('Failed to get bookmarks: $e', code: 'GET_BOOKMARKS_ERROR');
    }
  }

  Future<List<WorkModel>> getWorkSubscriptions() async {
    if (!isAuthenticated) throw AuthException('Must be logged in');
    try {
      final subs = await _authSession!.getWorkSubscriptions();
      return subs.map((work) => _mapWorkToModel(work)).toList();
    } catch (e) {
      throw NetworkException('Failed to get subscriptions: $e', code: 'GET_SUBSCRIPTIONS_ERROR');
    }
  }

  Future<Uint8List> downloadWorkFile(int workId, {String filetype = 'PDF'}) async {
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      return await work.download(filetype);
    } catch (e) {
      throw DownloadException('Failed to download work: $e', code: 'DOWNLOAD_ERROR');
    }
  }

  WorkModel _mapWorkToModel(ao3.Work work) {
    return WorkModel(
      id: work.id,
      title: work.title,
      authors: work.authors.map((u) => u.username).toList(),
      rating: work.rating,
      categories: work.categories,
      warnings: work.warnings,
      fandoms: work.fandoms,
      relationships: work.relationships,
      characters: work.characters,
      tags: work.tags,
      summary: work.summary,
      language: work.language,
      words: work.words,
      hits: work.hits,
      kudos: work.kudos,
      comments: work.comments,
      bookmarks: work.bookmarks,
      nchapters: work.nchapters,
      expectedChapters: work.expectedChapters,
      complete: work.complete,
      restricted: work.restricted,
      datePublished: work.datePublished,
      dateUpdated: work.dateUpdated,
      isBookmarked: work.isBookmarked,
      isSubscribed: work.isSubscribed,
      metadataJson: work.metadata.toString(),
    );
  }
}
