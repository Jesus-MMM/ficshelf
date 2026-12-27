import 'package:ao3_client/ao3.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';
import 'package:validators/validators.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
// import 'series.dart';
import 'utils.dart' as utils;

class GuestSession {
  final Dio _dio = Dio();
  var cookieJar = CookieJar();
  bool isAuthed = false;
  String? authenticityToken;
  String username = "";

  User get user => User(username, session: this, load: false);

  void dispose() {
    _dio.close();
  }

  /// Cambia el User-Agent de la sesión. `cf_clearance` va ligada al UA del
  /// navegador que completó el reto de Cloudflare: si Dio usa otro UA, AO3
  /// responde con el challenge aunque la cookie viaje.
  Future<void> setUserAgent(String ua) async {
    final headers = Map<String, dynamic>.from(_dio.options.headers);
    headers['User-Agent'] = ua;
    _dio.options.headers = headers;
  }

  /// User-Agent actual de Dio (diagnóstico de alineación con el WebView).
  String? get userAgent => _dio.options.headers['User-Agent'] as String?;

  GuestSession() {
    // Timeouts cortos: sin esto, una conexión atascada deja las descargas de
    // capítulos/obras colgadas indefinidamente (spinner eterno en el lector).
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 20);
    _dio.options.headers = {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Accept-Encoding': 'gzip, deflate',
      'Referer': 'https://archiveofourown.org/',
      'DNT': '1',
      'Connection': 'keep-alive',
      'Upgrade-Insecure-Requests': '1',
      'Sec-Fetch-Dest': 'document',
      'Sec-Fetch-Mode': 'navigate',
      'Sec-Fetch-Site': 'same-origin',
      'Sec-Fetch-User': '?1',
    };
    _dio.interceptors.add(CookieManager(cookieJar));
  }

  Future<Response> get(String url,
      {Map<String, dynamic>? headers,
      Session? session,
      bool followRedirects = true,
      ResponseType responseType = ResponseType.plain}) async {
    return await _dio.get(url,
        options: Options(
          headers: headers,
          followRedirects: followRedirects,
          responseType: responseType,
          validateStatus: (_) => true,
        ));
    // Requester requester = Requester(-1, 60, session: session);
    // Response req = await requester.request(url, headers: headers);
    // if (req.statusCode == 429) {
    //   throw utils.HTTPError(
    //       'We are being rate-limited. Try again in a while or reduce the number of requests');
    // }
    // return req;
  }

  Future<bool> kudos(Work work) async {
    return await utils.kudos(work, this);
  }

  Future<Response> post(
    String url, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? followRedirects,
  }) async {
    final res = await _dio.post(
      url,
      queryParameters: queryParameters,
      data: data,
      options: Options(
          headers: headers,
          followRedirects: followRedirects,
          validateStatus: (_) => true),
    );
    if (res.statusCode == 429) {
      throw utils.HTTPError(
          'We are being rate-limited. Try again in a while or reduce the number of requests');
    }
    return res;
  }

  Future<Response> delete(
    String url, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? followRedirects,
  }) async {
    final res = await _dio.post(
      url,
      queryParameters: queryParameters,
      data: data,
      options: Options(
          headers: headers,
          followRedirects: followRedirects,
          validateStatus: (_) => true),
    );
    if (res.statusCode == 429) {
      throw utils.HTTPError(
          'We are being rate-limited. Try again in a while or reduce the number of requests');
    }
    return res;
  }

  Future<void> refreshAuthToken() async {
    final url = isAuthed
        ? 'https://archiveofourown.org/users/$username'
        : 'https://archiveofourown.org';

    final res = await get(url);
    if (res.statusCode == 429) {
      throw utils.HTTPError(
          'We are being rate-limited. Try again in a while or reduce the number of requests');
    }

    final soup = parse(res.data);
    final token = soup.querySelector('input[name="authenticity_token"]');
    if (token == null) {
      throw utils.UnexpectedResponseError('Couldn\'t refresh token');
    }
    authenticityToken = token.attributes['value'];
  }

  Future<Document> request(String url,
      {Session? session, followRedirects = true}) async {
    Response res =
        await get(url, session: session, followRedirects: followRedirects);
    return parse(res.data.toString());
  }
}

class Session extends GuestSession {
  late String url;
  String password;

  List<Work>? _bookmarks;
  List<dynamic>? _subscriptions;
  List<Map<String, dynamic>>? _history;
  int _historyPagesCount = 1;

  Session(String username, this.password) {
    super.username = username;
    url = 'https://archiveofourown.org/users/$username';
  }

  Future<void> authenticate() async {
    final authenticityToken = await getAuthenticityToken();

    // Credenciales en el cuerpo del POST, como espera el formulario de AO3,
    // y no en la query: por la URL el password acabaría en logs y proxies.
    final body = Uri(
      queryParameters: <String, String>{
        'user[login]': username,
        'user[password]': password,
        'authenticity_token': authenticityToken,
      },
    ).query;
    await post(
      'https://archiveofourown.org/users/login',
      data: body,
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      },
    );

    // AO3 crea la sesión con la cookie `user_credentials`: sólo entonces el
    // login es real. Antes se marcaba isAuthed sin mirar la respuesta, y un
    // rechazo (contraseña incorrecta, reto de Cloudflare) parecía éxito.
    final cookies = await cookieJar.loadForRequest(
      Uri.parse('https://archiveofourown.org/'),
    );
    final hasSession = cookies.any((cookie) => cookie.name == 'user_credentials');
    if (!hasSession) {
      throw utils.LoginError(
        'AO3 rejected the credentials for this login. '
        'Check your username and password.',
      );
    }
    isAuthed = true;
  }

  Future<String> getAuthenticityToken() async {
    Response response = await get(
        "https://archiveofourown.org/token_dispenser.json",
        responseType: ResponseType.json);
    if (response.statusCode != 200 || response.data is! Map) {
      // Cloudflare (o AO3) devolvió una página HTML en vez del token: leer
      // `data['token']` sobre un String revienta con un TypeError sin mensaje
      // útil para quien usa la app.
      throw utils.LoginError(
        'AO3 did not return an authenticity token: the request was blocked '
        'by Cloudflare. Complete the challenge and try again.',
      );
    }
    final token = response.data['token'];
    if (token is! String || token.isEmpty) {
      throw utils.LoginError(
        'AO3 did not return an authenticity token: the response had no '
        'token. Complete the Cloudflare challenge and try again.',
      );
    }
    authenticityToken = token;
    return token;
  }

  Future<int> get _subscriptionPages async {
    final url =
        "https://archiveofourown.org/users/$username/subscriptions?page=1";
    final soup = await request(
      url,
    );
    final pages = soup.querySelector('ol[title="pagination"]');
    if (pages == null) {
      return 1;
    }
    int n = 1;
    for (final li in pages.querySelectorAll('li')) {
      final text = li.text;
      // Check if the text is a number
      if (isNumeric(text)) {
        n = int.parse(text);
      }
    }
    return n;
  }

  Future<List<Work>> getWorkSubscriptions({bool useThreading = false}) async {
    final subs = await getSubscriptions(useThreading: useThreading);
    return subs.whereType<Work>().toList();
  }

//  List<Series> getSeriesSubscriptions({bool useThreading = false}) {
//    final subs = getSubscriptions(useThreading: useThreading);
//    return subs.whereType<Series>().toList();
//  }

  Future<List<User>> getUserSubscriptions({bool useThreading = false}) async {
    final subs = await getSubscriptions(useThreading: useThreading);
    return subs.whereType<User>().toList();
  }

  Future<List> getSubscriptions({bool useThreading = false}) async {
    if (_subscriptions == null) {
      if (useThreading) {
        await loadSubscriptionsThreaded();
      } else {
        _subscriptions = [];
        for (int page = 0; page < await _subscriptionPages; page++) {
          await _loadSubscriptions(page: page + 1);
        }
      }
    }
    return _subscriptions!;
  }

  Future<void> loadSubscriptionsThreaded() async {
    final threads = <Future>[];
    _subscriptions = [];
    for (int page = 0; page < await _subscriptionPages; page++) {
      threads.add(_loadSubscriptions(page: page + 1, threaded: true));
    }
    await Future.wait(threads);
  }

  Future<void> _loadSubscriptions({int page = 1, bool threaded = false}) async {
    final url =
        "https://archiveofourown.org/users/$username/subscriptions?page=$page";

    final soup = await request(url);
    final subscriptions = soup.querySelector('dl.subscription.index.group');
    if (subscriptions != null) {
      for (final sub in subscriptions.querySelectorAll('dt')) {
        String type = 'work';
        User? user;
        int? series;
        int? workId;
        String? workName;
        final authors = <User>[];
        for (final a in sub.querySelectorAll('a')) {
          if (a.attributes.containsKey('rel')) {
            if (a.attributes['rel']!.contains('author')) {
              authors.add(User(a.text, load: false));
            }
          } else if (a.attributes['href']!.startsWith('/works')) {
            workName = a.text;
            workId = utils.workIdFromUrl(a.attributes['href']!);
          } else if (a.attributes['href']!.startsWith('/users')) {
            type = 'user';
            user = User(a.text, load: false);
          } else {
            type = 'series';
            workName = a.text;
            series = int.parse(a.attributes['href']!.split('/').last);
          }
        }
        if (type == 'work') {
          final newWork = Work(workId!);
          newWork.title = workName;
          newWork.authors = authors;
          _subscriptions!.add(newWork);
        } else if (type == 'user') {
          _subscriptions!.add(user);
        }
        //  else if (type == 'series') {
        //    final newSeries = Series(series!, load: false);
        //    newSeries.name = workName;
        //    newSeries.authors = authors;
        //    _subscriptions!.add(newSeries);
        //  }
      }
    }
  }

  get _historyPages async {
    final url = "https://archiveofourown.org/users/$username/readings?page=1";
    final soup = await request(url);
    final pages = soup.querySelector('ol[title="pagination"]');
    if (pages == null) {
      return 1;
    }
    int n = 1;
    for (final li in pages.querySelectorAll('li')) {
      final text = li.text;
      if (isNumeric(text)) {
        n = int.parse(text);
      }
    }
    _historyPagesCount = n;
  }

  Future<List<Map<String, dynamic>>> getHistory(
      {int page = 1, GuestSession? session}) async {
    _history = [];
    await _historyPages;
    if (page > _historyPagesCount) {
      throw utils.HTTPError(
          "Page number exceeds the number of pages in history");
    }
    await _loadHistory(page: page, session: session);
    return _history!;
  }

  Future<void> _loadHistory({int page = 1, GuestSession? session}) async {
    final url =
        "https://archiveofourown.org/users/$username/readings?page=$page";
    final soup = await request(url);
    final history = soup.querySelector('ol.reading.work.index.group');
    if (history != null) {
      for (final item in history.querySelectorAll('li[role="article"]')) {
        if (item.querySelector("h4") == null || item.classes.contains('deleted')) {
          continue;
        }

        Work newWork = getWorkFromBanner(item, session: session);
        newWork.session = this;

        DateTime? visitedDate;
        int visitedNum = 1;
        bool hasUpdated = true;
        for (final viewed in item.querySelectorAll('h4.viewed.heading')) {
          final dataString = viewed.text;
          final dateStr = RegExp(r'Last visited: (\d{2} .+ \d{4})')
              .firstMatch(dataString)
              ?.group(1);
          if (dateStr != null) {
            visitedDate = parseDate(dateStr);
          }

          final visitedStr =
              RegExp(r'Visited (\d+) times').firstMatch(dataString)?.group(1);
          if (visitedStr != null) {
            visitedNum = int.parse(visitedStr);
          }

          final updatedStr = RegExp(
                  r'Latest version') //(r'\((.+)\)'): for selecting the text in the brackets
              .firstMatch(dataString)
              ?.group(0);
          if (updatedStr != null) {
            hasUpdated = false;
          }
        }

        final histItem = {
          "work": newWork,
          "visitNum": visitedNum,
          "lastVisited": visitedDate,
          "hasUpdated": hasUpdated
        };
        if (!_history!.contains(histItem)) {
          _history!.add(histItem);
        }
      }
    }
  }

  Future<int> get _bookmarkPages async {
    final url = "https://archiveofourown.org/users/$username/bookmarks?page=1";
    final soup = await request(url);
    final pages = soup.querySelector('ol[title="pagination"]');
    if (pages == null) {
      return 1;
    }
    int n = 1;
    for (final li in pages.querySelectorAll('li')) {
      final text = li.text;
      if (isNumeric(text)) {
        n = int.parse(text);
      }
    }
    return n;
  }

  Future<List<Work>> getBookmarks({int page = 0, GuestSession? session}) async {
    _bookmarks = [];
    // Antes: bucles sin await (las descargas corrían en paralelo y se devolvía la
    // lista vacía) y se descargaban TODAS las páginas ignorando la pedida.
    final totalPages = await _bookmarkPages;
    if (page > 0) {
      await _loadBookmarks(page: page, session: session);
    } else {
      for (int p = 1; p <= totalPages; p++) {
        await _loadBookmarks(page: p, session: session);
      }
    }
    return _bookmarks!;
  }

  Future<void> _loadBookmarks({int page = 1, GuestSession? session}) async {
    final url =
        "https://archiveofourown.org/users/$username/bookmarks?commit=Sort+and+Filter&bookmark_search%5Dsort_column%5D=bookmarkable_date&page=$page";
    final soup = await request(url);
    final bookmarks = soup.querySelector('ol.bookmark.index.group');
    if (bookmarks != null) {
      for (final bookm in bookmarks.querySelectorAll('li[role="article"]')) {
        if (bookm.querySelector('h4') != null && !bookm.classes.contains('deleted')) {
          Work newWork = getWorkFromBanner(bookm, session: session);

          // Get whether the bookmark is recommended
          for (final span
              in bookm.querySelector('p')!.querySelectorAll('span')) {
            if (span.attributes.containsKey('title')) {
              if (span.attributes['title'] == 'Rec') {}
            }
          }

          if (!_bookmarks!.contains(newWork)) {
            _bookmarks!.add(newWork);
          }
        }
      }
    }
  }

  Future<int> get bookmarks async {
    final url = "https://archiveofourown.org/users/$username/bookmarks?page=1";
    final soup = await request(url.toString());
    final div =
        soup.querySelector('div.bookmarks-index.dashboard.filtered.region');
    if (div != null) {
      final h2 = div.querySelector('h2')!.text.split(' ');
      return int.parse(h2[0].replaceAll(',', ''));
    }
    return 0;
  }

  Future<Map<String, int>> getStatistics({int? year}) async {
    final yearStr = year == null ? 'All+Years' : year.toString();
    final url =
        'https://archiveofourown.org/users/$username/stats?year=$yearStr';
    final soup = await request(url);
    final stats = <String, int>{};
    final dt = soup.querySelector('dl.statistics.meta.group');
    if (dt != null) {
      for (final field in dt.querySelectorAll('dt')) {
        final name = field.text.trim().toLowerCase().replaceAll(' ', '_');
        if (field.nextElementSibling != null &&
            field.nextElementSibling!.nextElementSibling != null) {
          final value = field.nextElementSibling!.nextElementSibling!.text
              .replaceAll(',', '');
          if (isNumeric(value)) {
            stats[name] = int.parse(value);
          }
        }
      }
    }
    return stats;
  }

  static String strFormat(String string) {
    return string.replaceAll(',', '');
  }

  Future<List<Work>> getMarkedForLater(
      {int sleep = 1, int timeoutSleep = 60}) async {
    final url =
        'https://archiveofourown.org/users/$username/readings?page=1&show=to-read';
    final soup = await request(url);
    final pageRaw =
        soup.querySelector('ol.pagination.actions')!.querySelectorAll('li');
    final maxPage = int.parse(pageRaw[pageRaw.length - 2].text);
    final works = <Work>[];
    for (int page = 0; page < maxPage; page++) {
      bool grabbed = false;
      while (!grabbed) {
        try {
          final workPage = await request(
              'https://archiveofourown.org/users/$username/readings?page=${page + 1}&show=to-read');
          final worksRaw = workPage.querySelectorAll('li[role="article"]');
          for (final work in worksRaw) {
            try {
              final workId = int.parse(work
                  .querySelector('h4')!
                  .querySelector('a')!
                  .attributes['href']!
                  .split('/')[2]);
              works.add(Work(workId, session: this));
            } catch (e) {
              // Ignore utils.AttributeError
            }
          }
          grabbed = true;
        } on utils.HTTPError {
          await Future.delayed(Duration(seconds: sleep));
        }
      }
      await Future.delayed(Duration(seconds: sleep));
    }
    return works;
  }
}
