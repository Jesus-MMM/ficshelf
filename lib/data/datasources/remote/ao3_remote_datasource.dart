import 'dart:convert';
import 'dart:developer' as dev;
import 'package:ao3_client/ao3.dart' as ao3;
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' show parse;
import '../../../core/utils/trace.dart';
import '../../models/work_model.dart';
import '../../models/chapter_model.dart';
import '../../../core/errors/exceptions.dart';
import '../../../core/services/webview_service.dart';
import 'ao3_catalog.dart';

class Ao3RemoteDataSource {
  ao3.GuestSession? _session;
  ao3.Session? _authSession;
  WebViewService? _webViewService;

  bool _userAgentNeedsSync = true;

  WebViewService? get webViewService => _webViewService;

  /// true mientras el UA de Dio no coincida con el del WebView.
  bool get userAgentNeedsSync => _userAgentNeedsSync;

  /// Alinea el User-Agent de las peticiones Dio con el del WebView.
  /// Necesario porque `cf_clearance` se emite ligada al UA del navegador:
  /// con un UA distinto, Cloudflare sigue bloqueando aunque la cookie viaje.
  Future<void> setUserAgent(String ua) async {
    try {
      await _session?.setUserAgent(ua);
      _userAgentNeedsSync = false;
      dev.log(
        '[AO3 Datasource] User-Agent aligned with WebView',
        name: 'ao3.debug',
      );
    } catch (e) {
      dev.log('[AO3 Datasource] setUserAgent failed: $e', name: 'ao3.debug');
    }
  }

  void attachWebView(WebViewService service) {
    _webViewService = service;
  }

  bool get isAuthenticated => _authSession?.isAuthed ?? false;
  String? get currentUsername => _authSession?.username;
  ao3.GuestSession? get session => _authSession ?? _session;

  Future<void> initialize() async {
    _session = ao3.GuestSession();
  }

  /// Fábrica de la sesión autenticada, sustituible en pruebas.
  @visibleForTesting
  ao3.Session Function(String username, String password) createAuthSession =
      ao3.Session.new;

  Future<bool> login(String username, String password) async {
    try {
      final authSession = createAuthSession(username, password);
      // El gate ya resolvió Cloudflare para la sesión invitada: sin heredar
      // sus cookies (cf_clearance) y su User-Agent, el login salía con una
      // jarra virgen y Cloudflare devolvía el reto aunque las credenciales
      // fueran buenas.
      await adoptSessionState(from: _session, to: authSession);
      _authSession = authSession;
      await authSession.authenticate();
      return authSession.isAuthed;
    } on ao3.LoginError catch (e) {
      throw AuthException(e.message, code: 'LOGIN_FAILED');
    } catch (e) {
      throw NetworkException('Failed to login: $e', code: 'LOGIN_ERROR');
    }
  }

  /// Copia el estado de red de una sesión AO3 a otra (cookies y User-Agent).
  ///
  /// `cf_clearance` es obligatoria cuando Cloudflare está delante y va ligada
  /// al User-Agent: la sesión nueva debe salir con exactamente lo que el gate
  /// ya aprobó.
  @visibleForTesting
  static Future<void> adoptSessionState({
    required ao3.GuestSession? from,
    required ao3.GuestSession to,
  }) async {
    if (from == null) return;
    final uri = Uri.parse('https://archiveofourown.org/');

    final ua = from.userAgent;
    if (ua != null && ua.isNotEmpty) {
      await to.setUserAgent(ua);
    }
    final cookies = await from.cookieJar.loadForRequest(uri);
    if (cookies.isNotEmpty) {
      await to.cookieJar.saveFromResponse(uri, cookies);
    }
  }

  Future<void> logout() async {
    _authSession?.dispose();
    _authSession = null;
    // La sesión invitada se conserva: lleva las cookies de Cloudflare y el
    // User-Agent alineado con el WebView. Recrearla dejaba el siguiente login
    // expuesto al reto (jarra vacía) sin que _userAgentNeedsSync lo detectara.
    _session ??= ao3.GuestSession();
  }

  Future<void> setSessionFromCookies(String cookieJar) async {
    _session = ao3.GuestSession();
  }

  ChapterModel? _firstChapter;
  DateTime? _webUntil;
  bool get _preferWeb =>
      _webViewService?.isAvailable == true &&
      (_webUntil?.isAfter(DateTime.now()) ?? false);
  void _preferWebTemporarily() {
    _webUntil = DateTime.now().add(const Duration(minutes: 5));
  }

  Future<WorkModel> fetchWork(int workId) async {
    _indexes.remove(workId);
    if (_firstChapter?.workId == workId) _firstChapter = null;
    if (_preferWeb) return _fetchWorkViaWebView(workId);
    try {
      return await _fetchWorkViaDio(workId).timeout(const Duration(seconds: 5));
    } catch (e) {
      dev.log(
        '[AO3 Datasource] Dio fetchWork failed: $e, trying WebView',
        name: 'ao3.debug',
      );
      _preferWebTemporarily();
      return await _fetchWorkViaWebView(workId);
    }
  }

  Future<WorkModel> _fetchWorkViaDio(int workId) async {
    final work = ao3.Work(workId, session: session);
    // La app ya descarga capítulos por su cuenta vía fetchChapter; cargar TODOS los
    // capítulos aquí hacía 1 request HTTP extra por capítulo en cada apertura de obra.
    await work.reload(shouldLoadChapters: false);
    return _parseDetails(work);
  }

  /// Detecta respuestas "engañosas": AO3 devuelve 200 con una página de login
  /// (obras restringidas a usuarios) o una página sin datos. Sin este chequeo
  /// el parser no lanza error y la obra aparece con todos los campos vacíos.
  void _assertWorkPageIsReal(ao3.Work work) {
    final heading = work.heading ?? '';
    if (heading.contains('Error 404')) {
      throw NetworkException('Work not found', code: 'WORK_NOT_FOUND');
    }
    final isLogin =
        heading.toLowerCase().contains('login') ||
        heading.toLowerCase().contains('log in');
    final hasData = work.title.isNotEmpty || work.authors.isNotEmpty;
    if (isLogin || !hasData) {
      throw NetworkException(
        isLogin
            ? 'This work is restricted to logged-in AO3 users. Log in from Profile to read it.'
            : 'AO3 returned a page without work data. Try again or solve the Cloudflare challenge.',
        code: isLogin ? 'WORK_RESTRICTED' : 'WORK_EMPTY_PAGE',
      );
    }
  }

  Future<WorkModel> _fetchWorkViaWebView(int workId) async {
    if (_webViewService == null) {
      throw NetworkException(
        'WebView not available for fallback',
        code: 'FETCH_WORK_ERROR',
      );
    }
    final url = 'https://archiveofourown.org/works/$workId?view_adult=true';
    final html = await _webViewService!.fetchHtml(url, diagnostics: false);
    final work = ao3.Work(workId, session: session);
    await work.reload(html: html, shouldLoadChapters: false);
    return _parseDetails(work);
  }

  WorkModel _parseDetails(ao3.Work work) {
    _assertWorkPageIsReal(work);
    final model = _mapWorkToModel(work);
    final ids = work.chapters.map((c) => c.id?.toString()).toList();
    _rememberIndex(work.id, ids);
    final html = work.firstChapterHtml;
    if (html != null && html.trim().isNotEmpty) {
      _firstChapter = ChapterModel(
        id: work.chapters.firstOrNull?.id,
        workId: work.id,
        number: 1,
        title: 'Chapter 1',
        text: html,
        loaded: true,
        totalChapters: model.nchapters,
      );
    }
    return model;
  }

  Future<ChapterModel> fetchChapter(int workId, int chapterNumber) async {
    if (chapterNumber == 1 && _firstChapter?.workId == workId) {
      final first = _firstChapter!;
      _firstChapter = null;
      return first;
    }
    if (_preferWeb) return _fetchChapterViaWebView(workId, chapterNumber);
    try {
      return await _fetchChapterViaDio(
        workId,
        chapterNumber,
      ).timeout(const Duration(seconds: 5));
    } catch (_) {
      if (_webViewService?.isAvailable != true) rethrow;
      _preferWebTemporarily();
      return _fetchChapterViaWebView(workId, chapterNumber);
    }
  }

  // Un índice por obra evita volver a pedir la portada en cada capítulo.
  final _indexes = <int, List<String>>{};
  void _rememberIndex(int id, Iterable<String?> values) {
    if (values.any((v) => v == null)) return;
    final ids = values.whereType<String>().toList();
    if (ids.isEmpty || ids.any((v) => int.tryParse(v) == null)) return;
    if (_indexes.length >= 4) _indexes.remove(_indexes.keys.first);
    _indexes[id] = ids;
  }

  Future<ChapterModel> _fetchChapterViaDio(
    int workId,
    int chapterNumber,
  ) async {
    final requester = ao3.Requester(-1, 60);
    final cached = _indexes[workId];
    if (cached != null && chapterNumber > 0 && chapterNumber <= cached.length) {
      try {
        return await _chapterById(
          requester,
          workId,
          chapterNumber,
          cached[chapterNumber - 1],
          cached.length,
        );
      } catch (_) {
        _indexes.remove(workId);
        rethrow;
      }
    }
    final workUrl = 'https://archiveofourown.org/works/$workId?view_adult=true';
    Dbg.log('TRACE dio: request start');
    // Timeout a nivel DART (Future.timeout), no de Dio: verificado en
    // dispositivo que el request de la página de capítulo puede quedar
    // colgado indefinidamente sin que disparen connect/receiveTimeout de Dio.
    final response = await requester
        .request(workUrl, session: session)
        .timeout(const Duration(seconds: 10));
    Dbg.log(
      'TRACE dio: request done status=${response.statusCode} len=${response.data.toString().length}',
    );
    // Diagnóstico CF: si este UA no coincide con el del WebView que resolvió
    // el challenge, cf_clearance no vale para Dio y AO3 responde con reto.
    Dbg.log('TRACE dio: dio UA="${session?.userAgent}"');
    final soup = parse(response.data);
    Dbg.log('TRACE dio: parsed');

    final heading = soup.querySelector('h2.heading')?.text;
    Dbg.log('TRACE dio: heading done');
    if (heading?.contains('Error 404') ?? false) {
      throw NetworkException('Work $workId not found', code: 'WORK_NOT_FOUND');
    }

    final options = soup.querySelectorAll(
      '.chapter select[name="selected_id"] option',
    );
    Dbg.log('TRACE dio: options=${options.length}');
    if (options.isEmpty) {
      final article = soup.querySelector("div[role='article']");
      Dbg.log('TRACE dio: article=${article != null}');
      if (article != null && chapterNumber == 1) {
        return ChapterModel(
          workId: workId,
          number: 1,
          title: 'Chapter 1',
          text: article.innerHtml,
          loaded: true,
          totalChapters: 1,
        );
      }
      throw NetworkException(
        'Chapter $chapterNumber not found for work $workId '
        '(heading="${heading ?? 'null'}", options=${options.length})',
        code: 'FETCH_CHAPTER_ERROR',
      );
    }

    String? chapterId;
    for (int i = 0; i < options.length; i++) {
      if (i + 1 == chapterNumber) {
        chapterId = options[i].attributes['value'];
        break;
      }
    }
    if (chapterId == null || chapterId.isEmpty) {
      Dbg.log('TRACE dio: chapterId unresolved, trying article fallback');
      // No se pudo resolver el ID del capítulo (p. ej. página inesperada),
      // pero hay contenido visible: devolverlo en vez de fallar.
      final article = soup.querySelector("div[role='article']");
      if (chapterNumber == 1 &&
          article != null &&
          article.innerHtml.trim().isNotEmpty) {
        return ChapterModel(
          workId: workId,
          number: chapterNumber,
          title: 'Chapter $chapterNumber',
          text: article.innerHtml,
          loaded: true,
        );
      }
      throw NetworkException(
        'Chapter $chapterNumber not found for work $workId',
        code: 'FETCH_CHAPTER_ERROR',
      );
    }

    _rememberIndex(workId, options.map((o) => o.attributes['value']));
    return _chapterById(
      requester,
      workId,
      chapterNumber,
      chapterId,
      options.length,
    );
  }

  Future<ChapterModel> _chapterById(
    ao3.Requester requester,
    int workId,
    int chapterNumber,
    String chapterId,
    int count,
  ) async {
    final chapterUrl =
        'https://archiveofourown.org/works/$workId/chapters/$chapterId?view_adult=true';
    Dbg.log('TRACE dio: chapter request start -> $chapterUrl');
    final chapterResponse = await requester
        .request(chapterUrl, session: session)
        .timeout(const Duration(seconds: 10));
    Dbg.log(
      'TRACE dio: chapter request done status=${chapterResponse.statusCode} len=${chapterResponse.data.toString().length}',
    );
    final chapterSoup = parse(chapterResponse.data);

    final article = chapterSoup.querySelector("div[role='article']");
    if (article == null) throw NetworkException('Chapter unavailable');
    final chapterText = article.innerHtml;

    final titleEl = chapterSoup.querySelector("h3.title a");
    final chapterTitle = titleEl?.text.trim();

    // Total de capítulos: el selector del índice de AO3 lista TODOS los
    // capítulos (en la página de obra y también en la de capítulo). Sin esto,
    // si la ficha de la obra fallaba (p. ej. Cloudflare), el lector quedaba
    // clavado en "1/1" con la lista de capítulos vacía.
    final chapterSelectorOptions = chapterSoup.querySelectorAll(
      '.chapter select[name="selected_id"] option',
    );
    final totalChapters = count > 0
        ? count
        : (chapterSelectorOptions.isNotEmpty
              ? chapterSelectorOptions.length
              : null);

    return ChapterModel(
      id: int.tryParse(chapterId),
      workId: workId,
      number: chapterNumber,
      title: chapterTitle ?? 'Chapter $chapterNumber',
      text: chapterText,
      loaded: true,
      totalChapters: totalChapters,
    );
  }

  Future<ChapterModel> _fetchChapterViaWebView(
    int workId,
    int chapterNumber,
  ) async {
    if (_webViewService == null) {
      throw NetworkException(
        'WebView not available for fallback',
        code: 'FETCH_CHAPTER_ERROR',
      );
    }

    final ids = _indexes[workId];
    if (ids != null && chapterNumber > 0 && chapterNumber <= ids.length) {
      return _webChapterById(
        workId,
        chapterNumber,
        ids[chapterNumber - 1],
        ids.length,
      );
    }
    // Navigate to the work page to get chapter IDs
    final workUrl = 'https://archiveofourown.org/works/$workId?view_adult=true';
    final workHtml = await _webViewService!.fetchHtml(
      workUrl,
      diagnostics: false,
    );
    Dbg.log('TRACE ds: webview work html len=${workHtml.length}');
    final soup = parse(workHtml);
    Dbg.log('TRACE ds: parsed');
    final options = soup.querySelectorAll(
      '.chapter select[name="selected_id"] option',
    );
    String? chapterId;
    for (var i = 0; i < options.length; i++) {
      if (i + 1 == chapterNumber) {
        chapterId = options[i].attributes['value'];
        break;
      }
    }

    if (chapterId == null) {
      // If no chapter selector found, try to read article from work page (oneshot)
      final article = soup.querySelector("div[role='article']");
      if (article != null && chapterNumber == 1) {
        final titleEl = soup.querySelector("h3.title a");
        final chapterTitle = titleEl?.text.trim();
        return ChapterModel(
          workId: workId,
          number: 1,
          title: chapterTitle ?? 'Chapter 1',
          text: article.innerHtml,
          loaded: true,
          totalChapters: 1,
        );
      }
      throw NetworkException(
        'Chapter $chapterNumber not found for work $workId',
        code: 'FETCH_CHAPTER_ERROR',
      );
    }

    _rememberIndex(workId, options.map((o) => o.attributes['value']));
    return _webChapterById(workId, chapterNumber, chapterId, options.length);
  }

  Future<ChapterModel> _webChapterById(
    int workId,
    int chapterNumber,
    String chapterId,
    int count,
  ) async {
    final chapterUrl =
        'https://archiveofourown.org/works/$workId/chapters/$chapterId?view_adult=true';
    final chapterHtml = await _webViewService!.fetchHtml(
      chapterUrl,
      diagnostics: false,
    );
    Dbg.log('TRACE ds: chapter html len=${chapterHtml.length}');
    final chapterSoup = parse(chapterHtml);
    Dbg.log('TRACE ds: chapter parsed');
    final article = chapterSoup.querySelector("div[role='article']");
    Dbg.log('TRACE ds: article=${article != null}');
    if (article == null) throw NetworkException('Chapter unavailable');
    final chapterText = article.innerHtml;
    Dbg.log('TRACE ds: text len=${chapterText.length}');

    final titleEl = chapterSoup.querySelector("h3.title a");
    final chapterTitle = titleEl?.text.trim();
    Dbg.log('TRACE ds: title=$chapterTitle');

    // Mismo cálculo del total que en el camino Dio (ver comentario allí).
    final chapterSelectorOptions = chapterSoup.querySelectorAll(
      '.chapter select[name="selected_id"] option',
    );
    final totalChapters = count > 0
        ? count
        : (chapterSelectorOptions.isNotEmpty
              ? chapterSelectorOptions.length
              : null);

    return ChapterModel(
      id: int.tryParse(chapterId),
      workId: workId,
      number: chapterNumber,
      title: chapterTitle ?? 'Chapter $chapterNumber',
      text: chapterText,
      loaded: true,
      totalChapters: totalChapters,
    );
  }

  Future<Map<String, dynamic>> searchWorks({
    String? anyField,
    String? title,
    String? author,
    String? fandoms,
    String? characters,
    String? relationships,
    String? excludedTags,
    int? category,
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
    String sortColumn = '_score',
    String sortDirection = 'desc',
    int page = 1,
  }) async {
    try {
      dev.log(
        '[AO3 Search] Parameters: anyField="$anyField", title="$title", '
        'author="$author", fandoms="$fandoms", characters="$characters", '
        'relationships="$relationships", tags="$tags", language="$language", '
        'rating=$rating, completionStatus=$completionStatus, '
        'minWords=$minWords, maxWords=$maxWords, minHits=$minHits, maxHits=$maxHits, '
        'minKudos=$minKudos, maxKudos=$maxKudos, '
        'sortColumn=$sortColumn, sortDirection=$sortDirection, page=$page',
        name: 'ao3.debug',
      );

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
            ? ao3.Constraint(
                lowerBound: minBookmarks ?? 0,
                upperBound: maxBookmarks,
              )
            : null,
        excludedTags: excludedTags ?? '',
        category: category,
        comments: minComments != null || maxComments != null
            ? ao3.Constraint(
                lowerBound: minComments ?? 0,
                upperBound: maxComments,
              )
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
        fetchHtml: _webViewService != null && _webViewService!.isAvailable
            ? (url) => _webViewService!.fetchHtml(url)
            : null,
      );
      await search.update();
      dev.log(
        '[AO3 Search] Response: totalResults=${search.totalResults}, '
        'pages=${search.pages}, resultsCount=${search.results.length}, '
        'firstResultTitle="${search.results.isNotEmpty ? search.results.first.title : 'N/A'}"',
        name: 'ao3.debug',
      );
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
          : e.toString().contains('cf-browser-verification') ||
                e.toString().contains('525')
          ? 'Check the AO3 connection in Profile, then try again.'
          : 'Search failed. Try again later.';
      dev.log('[AO3 Search] ERROR: $e', name: 'ao3.debug');
      throw NetworkException(msg, code: 'SEARCH_ERROR');
    }
  }

  Future<CatalogPage> catalog(String path) async {
    if (path != '/media' &&
        !isMediumPath(path) &&
        !path.startsWith('/tags/search?')) {
      throw ArgumentError.value(path);
    }
    final url = 'https://archiveofourown.org$path';
    final web = _webViewService;
    final String html;
    if (web != null && web.isAvailable) {
      html = await web.fetchHtml(
        url,
        diagnostics: false,
        timeout: const Duration(seconds: 60),
      );
    } else {
      final response = await ao3.Requester(
        -1,
        60,
      ).request(url, session: session);
      if (response.statusCode != 200) {
        throw NetworkException(
          'AO3 returned ${response.statusCode}. Try again later.',
        );
      }
      html = response.data.toString();
    }
    return compute(parseCatalog, (path: path, html: html));
  }

  Future<List<String>> suggestions(String field, String term) async {
    final type = switch (field) {
      'Fandom' => 'fandom',
      'Characters' => 'character',
      'Relationships' => 'relationship',
      _ => 'tag',
    };
    final uri = Uri.https('archiveofourown.org', '/autocomplete/$type', {
      'term': term,
    });
    final response = await ao3.Requester(
      -1,
      60,
    ).request(uri.toString(), session: session);
    final rows = response.data is String
        ? jsonDecode(response.data)
        : response.data;
    return [
      for (final row in rows as List)
        if (row is Map && (row['name'] ?? row['value']) is String)
          (row['name'] ?? row['value']) as String,
    ];
  }

  Future<List<Map<String, String>>> autocompleteFandom(String query) async {
    try {
      return await ao3.searchFandom(query);
    } catch (e) {
      throw NetworkException(
        'Fandom search failed: $e',
        code: 'FANDOM_SEARCH_ERROR',
      );
    }
  }

  Future<List<Map<String, String>>> autocompleteTags(String query) async {
    try {
      return await ao3.searchTags(query);
    } catch (e) {
      throw NetworkException('Tag search failed: $e', code: 'TAG_SEARCH_ERROR');
    }
  }

  Future<List<Map<String, String>>> autocompleteRelationship(
    String query,
  ) async {
    try {
      return await ao3.searchRelationship(query);
    } catch (e) {
      throw NetworkException(
        'Relationship search failed: $e',
        code: 'RELATIONSHIP_SEARCH_ERROR',
      );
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

  Future<void> bookmarkWork(
    int workId, {
    String? notes,
    bool private = false,
    bool recommend = false,
  }) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to bookmark');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.bookmark(
        notes: notes ?? '',
        private: private,
        recommend: recommend,
      );
    } catch (e) {
      throw NetworkException('Failed to bookmark: $e', code: 'BOOKMARK_ERROR');
    }
  }

  Future<void> deleteBookmark(int workId) async {
    if (!isAuthenticated) {
      throw AuthException('Must be logged in to delete bookmark');
    }
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.deleteBookmark();
    } catch (e) {
      throw NetworkException(
        'Failed to delete bookmark: $e',
        code: 'DELETE_BOOKMARK_ERROR',
      );
    }
  }

  Future<void> subscribeToWork(int workId) async {
    if (!isAuthenticated) throw AuthException('Must be logged in to subscribe');
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.subscribe();
    } catch (e) {
      throw NetworkException(
        'Failed to subscribe: $e',
        code: 'SUBSCRIBE_ERROR',
      );
    }
  }

  Future<void> unsubscribeFromWork(int workId) async {
    if (!isAuthenticated) {
      throw AuthException('Must be logged in to unsubscribe');
    }
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      await work.unsubscribe();
    } catch (e) {
      throw NetworkException(
        'Failed to unsubscribe: $e',
        code: 'UNSUBSCRIBE_ERROR',
      );
    }
  }

  Future<List<WorkModel>> getBookmarks({int page = 1}) async {
    if (!isAuthenticated) throw AuthException('Must be logged in');
    try {
      final bookmarks = await _authSession!.getBookmarks(
        page: page,
        session: session,
      );
      return bookmarks.map((work) => _mapWorkToModel(work)).toList();
    } catch (e) {
      throw NetworkException(
        'Failed to get bookmarks: $e',
        code: 'GET_BOOKMARKS_ERROR',
      );
    }
  }

  Future<List<WorkModel>> getWorkSubscriptions() async {
    if (!isAuthenticated) throw AuthException('Must be logged in');
    try {
      final subs = await _authSession!.getWorkSubscriptions();
      return subs.map((work) => _mapWorkToModel(work)).toList();
    } catch (e) {
      throw NetworkException(
        'Failed to get subscriptions: $e',
        code: 'GET_SUBSCRIPTIONS_ERROR',
      );
    }
  }

  Future<Uint8List> downloadWorkFile(
    int workId, {
    String filetype = 'PDF',
  }) async {
    try {
      final work = ao3.Work(workId, session: session);
      await work.reload();
      return await work.download(filetype);
    } catch (e) {
      throw DownloadException(
        'Failed to download work: $e',
        code: 'DOWNLOAD_ERROR',
      );
    }
  }

  WorkModel _mapWorkToModel(ao3.Work work) {
    DateTime? datePublished;
    DateTime? dateUpdated;
    try {
      datePublished = work.datePublished;
    } catch (_) {}
    try {
      dateUpdated = work.dateUpdated;
    } catch (_) {}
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
      complete: (() {
        try {
          return work.complete;
        } catch (_) {
          return false;
        }
      })(),
      restricted: work.restricted,
      datePublished: datePublished,
      dateUpdated: dateUpdated,
      isBookmarked: false,
      isSubscribed: false,
      metadataJson: (() {
        try {
          return work.metadata.toString();
        } catch (_) {
          return null;
        }
      })(),
    );
  }
}
