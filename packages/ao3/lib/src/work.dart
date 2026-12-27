import 'dart:io';
import 'dart:typed_data';

import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';

import 'chapter.dart';
import 'requester.dart';
// import 'comment.dart' as commentClass;
// import 'series.dart';
import 'session.dart';
import 'user.dart';
import 'utils.dart' as utils;

class Work {
  final int id;
  late GuestSession? _session;
  List<Chapter> chapters = [];
  Document? _soup;
  String? heading;
  List<User>? _authors = [];
  List<String>? _categories = [];
  int? _nchapters;
  List<String>? _characters;
  bool? _complete;
  DateTime? _datePublished;
  DateTime? _dateUpdated;
  int? _expectedChapters;
  List<String>? _fandoms;
  int? _hits;
  int? _comments;
  int? _kudos;
  String? _language;
  String? _rating;
  List<String>? _relationships;
  bool? _restricted;
  // List<Series> _series = [];
  String? _summary;
  List<String>? _tags;
  String? _title;
  List<String>? _warnings;
  int? _words;
  int? _bookmarks;
  List<String>? _collections;
  bool? _isSubscribed;
  bool? _isBookmarked;
  Map<String, String> chapterIds = {};

  Work(this.id, {GuestSession? session}) {
    _session = session;
  }

  String? get authenticityToken {
    if (!loaded) {
      return null;
    }

    final document = _soup!;
    final token = document.querySelector("meta[name='csrf-token']");
    return token?.attributes["content"] ?? "";
  }

  List<User> get authors {
    if (_authors != null) {
      return _authors!;
    }
    final document = _soup!;
    final authors = document.querySelectorAll("h3.byline.heading");
    if (authors.isEmpty) {
      return [];
    }
    final links = authors.first.querySelectorAll('a[rel="author"]');
    final names = links.isEmpty
        ? authors.first.text.split(',')
        : links.map((link) => link.text);
    final authorList = [
      for (final name in names)
        if (name.trim().isNotEmpty) User(name.trim(), session: _session, load: false),
    ];
    _authors = authorList;
    return authorList;
  }

  // List<Series> get series {
  //   final document = _soup!;
  //   final dd = document.querySelector("dd.series");
  //   if (dd == null) {
  //     return [];
  //   }

  //   final seriesList = <Series>[];
  //   for (final span in dd.querySelectorAll("span.position")) {
  //     final seriesId = int.parse(
  //         span.querySelector("a")!.attributes["href"]!.split("/").last);
  //     final seriesName = span.querySelector("a")!.text;
  //     final series = Series(seriesId, session: _session, load: false);
  //     series.name = seriesName;
  //     seriesList.add(series);
  //   }
  //   return seriesList;
  // }

  set authors(List<User> authors) {
    _authors = authors;
  }

  int get bookmarks {
    if (_bookmarks != null) {
      return _bookmarks!;
    }
    final document = _soup!;
    final bookmarks = document.querySelector("dd.bookmarks");
    if (bookmarks == null) {
      return 0;
    }
    return int.parse(strFormat(bookmarks.text));
  }

  set bookmarks(int? bookmarks) {
    _bookmarks = bookmarks;
  }

  List<String> get categories {
    if (_categories!=null) {
      return _categories!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.category.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set categories(List<String> categories) {
    _categories = categories;
  }

  List<String> get characters {
    if (_characters!=null) {
      return _characters!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.character.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set characters(List<String> characters) {
    _characters = characters;
  }

  List<String> get collections {
    if (_collections!=null) {
      return _collections!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.collections");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("a").map((e) => e.text).toList();
  }

  set collections(List<String> collections) {
    _collections = collections;
  }
  int get comments {
    if (_comments != null) {
      return _comments!;
    }
    final document = _soup!;
    final comments = document.querySelector("dd.comments");
    if (comments == null) {
      return 0;
    }
    return int.parse(strFormat(comments.text));
  }

  set comments(int? comments) {
    _comments = comments;
  }

  bool get complete {
    if (_complete != null) {
      return _complete!;
    }
    final document = _soup!;
    final chapterStatus =
        document.querySelector("dd.chapters")?.text.split("/");
    if (chapterStatus == null || chapterStatus.length != 2) {
      throw Exception("Couldn't determine work completion status");
    }
    return chapterStatus[0] == chapterStatus[1];
  }

  set complete(bool? complete) {
    _complete = complete;
  }

  DateTime get dateEdited {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }
    final document = _soup!;
    final download = document.querySelector("li.download");
    if (download != null && download.querySelector("ul") != null) {
      final timestamp = int.parse(download
          .querySelector("ul")!
          .querySelector("a")!
          .attributes["href"]!
          .split("=")
          .last);
      return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    }
    return datePublished;
  }

  DateTime get datePublished {
    if (_datePublished != null) {
      return _datePublished!;
    }
    final document = _soup;
    if (document == null) {
      throw Exception("Work not loaded");
    }
    final dp = document.querySelector("dd.published")?.text;
    if (dp == null) {
      throw Exception("Couldn't find the publish date");
    }
    return DateTime.parse(dp);
  }

  set datePublished(DateTime? datePublished) {
    _datePublished = datePublished;
  }

  DateTime get dateUpdated {
    if (_dateUpdated != null) {
      return _dateUpdated!;
    }
    final document = _soup;
    if (document == null) {
      throw Exception("Work not loaded");
    }
    final update = document.querySelector("dd.status");
    if (update == null) {
      return datePublished;
    }
    final raw = update.text.replaceAll("-", "");
    return DateTime.tryParse(raw) ?? datePublished;
  }

  set dateUpdated(DateTime dateUpdated) {
    _dateUpdated = dateUpdated;
  }

  String get endNotes {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }
    final document = _soup!;
    final notes = document.querySelector("div#work_endnotes");
    if (notes == null) {
      return "";
    }
    return notes.querySelectorAll("p").map((e) => e.text).join("\n");
  }

  int? get expectedChapters {
    if (_expectedChapters != null) {
      return _expectedChapters;
    }
    final document = _soup!;
    final chapters = document.querySelector("dd.chapters");
    if (chapters == null) {
      return null;
    }
    final n = strFormat(chapters.text.split("/").last);
    if (int.tryParse(n) != null) {
      return int.parse(n);
    }
    return null;
  }

  set expectedChapters(int? expectedChapters) {
    _expectedChapters = expectedChapters;
  }

  List<String> get fandoms {
    if (_fandoms!=null) {
      return _fandoms!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.fandom.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set fandoms(List<String> fandoms) {
    _fandoms = fandoms;
  }

  int get hits {
    if (_hits != null) {
      return _hits!;
    }
    final document = _soup!;
    final hits = document.querySelector("dd.hits");
    if (hits == null) {
      return 0;
    }
    return int.parse(strFormat(hits.text));
  }

  set hits(int? hits) {
    _hits = hits;
  }

  bool get isSubscribed {
    if (_session == null || !_session!.isAuthed) {
      throw utils.AuthError(
          "You can only get a user ID using an authenticated session");
    }

    if(_isSubscribed == null) {
    final document = _soup!;
    final input = document.querySelector(
        "ul.work.navigation.actions li.subscribe input[name='commit'][value='Unsubscribe']");
    _isSubscribed = input != null;    
    }
    return _isSubscribed!;
  }

  int get kudos {
    if (_kudos != null) {
      return _kudos!;
    }
    final document = _soup!;
    final kudos = document.querySelector("dd.kudos");
    if (kudos == null) {
      return 0;
    }
    return int.parse(strFormat(kudos.text));
  }

  set kudos(int? kudos) {
    _kudos = kudos;
  }

  String get language {
    if (_language != null) {
      return _language!;
    }
    final document = _soup!;
    final language = document.querySelector("dd.language");
    if (language == null) {
      return "Unknown";
    }
    return language.text.trim();
  }

  set language(String? language) {
    _language = language;
  }

  bool get loaded {
    return _soup != null;
  }

  Map<String, dynamic> get metadata {
    Map<String, dynamic> metadata = {
      "bookmarks": bookmarks,
      "categories": categories,
      "nchapters": nchapters,
      "characters": characters,
      "complete": complete,
      "comments": comments,
      "expectedChapters": expectedChapters,
      "fandoms": fandoms,
      "hits": hits,
      "kudos": kudos,
      "language": language,
      "rating": rating,
      "relationships": relationships,
      "restricted": restricted,
      "status": status,
      "summary": summary,
      "tags": tags,
      "title": title,
      "warnings": warnings,
      "id": id,
      "words": words,
      "collections": collections,
      "dateEdited": dateEdited.toIso8601String(),
      "datePublished": datePublished.toIso8601String(),
      "dateUpdated": dateUpdated.toIso8601String(),
    };

    try {
      metadata["authors"] = authors.map((author) => author.username).toList();
    } catch (e) {
      // Ignore
    }

    // try {
    //   metadata["series"] = series.map((series) => series.name).toList();
    // } catch (e) {
    //   // Ignore
    // }

    try {
      metadata["chapterTitles"] =
          chapters.map((chapter) => chapter.title).toList();
    } catch (e) {
      // Ignore
    }

    return metadata;
  }

  int get nchapters {
    if (_nchapters != null) {
      return _nchapters!;
    }
    final document = _soup!;
    final chapters = document.querySelector("dd.chapters");
    if (chapters == null) {
      return 0;
    }
    return int.parse(strFormat(chapters.text.split("/").first));
  }

  set nchapters(int nchapters) {
    _nchapters = nchapters;
  }

  bool get oneshot {
    return nchapters == 1;
  }

  String? get rating {
    if (_rating != null) {
      return _rating;
    }
    final document = _soup!;
    final html = document.querySelector("dd.rating.tags");
    if (html == null) {
      return null;
    }
    return html.querySelector("a")?.text;
  }

  set rating(String? rating) {
    _rating = rating;
  }

  List<String> get relationships {
    if (_relationships!=null) {
      return _relationships!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.relationship.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set relationships(List<String> relationships) {
    _relationships = relationships;
  }

  bool get restricted {
    if (_restricted != null) {
      return _restricted!;
    }
    final document = _soup!;
    final img = document.querySelector("img[title='Restricted']");
    return img != null;
  }

  set restricted(bool? restricted) {
    _restricted = restricted;
  }

  // setter for session
  set session(GuestSession? session) {
    _session = session;
  }

  String get startNotes {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }
    final document = _soup!;
    final notes = document.querySelector("div.notes.module");
    if (notes == null) {
      return "";
    }
    return notes.querySelectorAll("p").map((e) => e.text.trim()).join("\n");
  }

  String get status {
    return nchapters == expectedChapters ? "Completed" : "Work in Progress";
  }

  String get summary {
    if (_summary != null) {
      return _summary!;
    }
    final document = _soup!;
    final div = document.querySelector("div.preface.group");
    if (div == null) {
      return "";
    }
    final html = div.querySelector("blockquote.userstuff");
    if (html == null) {
      return "";
    }
    return html.text;
  }

  set summary(String? summary) {
    _summary = summary;
  }

  List<String> get tags {
    if (_tags!=null) {
      return _tags!;
    }
    final document = _soup!;
    final html = document.querySelector("dd.freeform.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set tags(List<String> tags) {
    _tags = tags;
  }

  String get text {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }
    String text = "";
    for (final chapter in chapters) {
      text += chapter.text;
      text += "\n";
    }
    return text;
  }

  String get title {
    if (_title != null) {
      return _title!;
    }
    final document = _soup!;
    final title = document.querySelector("div.preface.group");
    if (title == null) {
      return "";
    }
    return title.querySelector("h2")?.text.trim() ?? "";
  }

  set title(String? title) {
    _title = title;
  }

  String get url {
    return "https://archiveofourown.org/works/$id";
  }

  List<String> get warnings {
    if (_warnings != null) {
      return _warnings!;
    }

    final document = _soup!;
    final html = document.querySelector("dd.warning.tags");
    if (html == null) {
      return [];
    }
    return html.querySelectorAll("li a").map((e) => e.text).toList();
  }

  set warnings(List<String> warnings) {
    _warnings = warnings;
  }

  int get words {
    if (_words != null) {
      return _words!;
    }
    final document = _soup!;
    final words = document.querySelector("dd.words");
    if (words == null) {
      return 0;
    }
    return int.parse(strFormat(words.text));
  }

  set words(int? words) {
    _words = words;
  }

  int? get _bookmarkId {
    if (_session == null || !_session!.isAuthed) {
      throw utils.AuthError(
          "You can only get a bookmark ID using an authenticated session");
    }
    final document = _soup!;
    final formDiv = document.querySelector("div#bookmark-form");
    if (formDiv == null || formDiv.querySelector("form") == null) {
      return null;
    }
    final form = formDiv.querySelector("form");
    if (form!.attributes["action"]?.startsWith("/bookmarks") ?? false) {
      final text = form.attributes["action"]!.split("/").last;
      if (int.tryParse(text) != null) {
        return int.parse(text);
      }
    }
    return null;
  }

  int get _subId {
    if (_session == null || !_session!.isAuthed) {
      throw utils.AuthError(
          "You can only get a user ID using an authenticated session");
    }

    final document = _soup!;
    final form =
        document.querySelector("ul.work.navigation.actions li.subscribe form");
    final id = form?.attributes["action"]?.split("/").last;
    return int.parse(id ?? "0");
  }

  @override
  bool operator ==(Object other) {
    return other is Work && other.id == id;
  }

  // Future<http.Response> comment(String commentText,
  //     {String email = "", String name = "", String? pseud}) async {
  //   if (!loaded) {
  //     throw utils.UnloadedError(
  //         "Work isn't loaded. Have you tried calling Work.reload()?");
  //   }

  //   if (_session == null) {
  //     throw utils.AuthError("Invalid session");
  //   }

  //   return await utils.comment(commentable: this, commentText:commentText, session:_session!, fullwork: true,
  //       email: email, name: name, pseud: pseud);
  // }

  Future<void> bookmark(
      {String notes = "",
      List<String>? tags,
      List<String>? collections,
      bool private = true,
      bool recommend = false,
      String? pseud}) async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    if (_session == null) {
      throw utils.AuthError("Invalid session");
    }

    _isBookmarked = true;
    await utils.bookmark(
        bookmarkable: this,
        session: _session! as Session,
        notes: notes,
        tags: tags,
        collections: collections,
        private: private,
        recommend: recommend,
        pseud: pseud);
  }

bool get isBookmarked {
    if (!loaded) {
        throw utils.UnloadedError("Work isn't loaded. Have you tried calling Work.reload()?");
    }

    if (_session == null && _session!.isAuthed) {
        throw utils.AuthError("Not authenticated");
    }

    if (_isBookmarked == null) {
        String bookmarkText = _soup!.querySelector("li.bookmark  a.bookmark_form_placement_open")!.text;
        _isBookmarked = bookmarkText == "Edit Bookmark";
    }
  
    return _isBookmarked!;
}

  Future<void> collect(List<String> collections) async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    if (_session == null) {
      throw utils.AuthError("Invalid session");
    }

    await utils.collect(
        collectable: this, session: _session!, collections: collections);
  }

  Future<void> deleteBookmark() async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    if (_session == null) {
      throw utils.AuthError("Invalid session");
    }

    if (_bookmarkId == null) {
      throw utils.BookmarkError("You don't have a bookmark here");
    }

    _isBookmarked = false;
    await utils.deleteBookmark(_bookmarkId!, _session!,
        authToken: authenticityToken);
  }

  Future<Uint8List> download(String filetype) async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    final document = _soup!;
    final downloadBtn = document.querySelector("li.download");
    if (downloadBtn == null) {
      throw utils.DownloadError("An error occurred while downloading the work");
    }

    for (final downloadType in downloadBtn.querySelectorAll("li")) {
      final downloadLink = downloadType.querySelector("a");
      if (downloadLink?.text.toUpperCase() == filetype.toUpperCase()) {
        final url =
            "https://archiveofourown.org/${downloadLink!.attributes["href"]}";
        final response = await _session!.get(url);
        if (response.statusCode == 429) {
          throw utils.HTTPError(
              "We are being rate-limited. Try again in a while or reduce the number of requests");
        }
        // If response is not successful, throw an error
        if (!response.statusMessage!.contains("OK")) {
          throw utils.DownloadError(
              "An error occurred while downloading the work");
        }
        return response.data as Uint8List;
      }
    }
    throw utils.UnexpectedResponseError(
        "Filetype '$filetype' is not available for download");
  }

  Future<void> downloadToFile(String filename,
      {String filetype = "PDF"}) async {
    final data = await download(filetype);
    await File(filename).writeAsBytes(data);
  }

  void fromJson(Map<String, dynamic> metadata) {
    bookmarks = metadata["bookmarks"];
    categories = metadata["categories"];
    nchapters = metadata["nchapters"];
    characters = metadata["characters"];
    complete = metadata["complete"];
    expectedChapters = metadata["expectedChapters"];
    fandoms = metadata["fandoms"];
    hits = metadata["hits"];
    kudos = metadata["kudos"];
    language = metadata["language"];
    rating = metadata["rating"];
    relationships = metadata["relationships"];
    restricted = metadata["restricted"];
    summary = metadata["summary"];
    tags = metadata["tags"];
    title = metadata["title"];
    warnings = metadata["warnings"];
    words = metadata["words"];
    collections = metadata["collections"];
    dateUpdated = DateTime.parse(metadata["dateUpdated"]);
    authors = metadata["authors"]
        .map<User>((author) => User(author, session: _session, load: false))
        .toList();
  }

  Future<Response> get(String url, {Map<String, String>? headers}) {
    return _session!.get(url, headers: headers);
  }

  Map<int, List<(String, int)>> getImages() {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    final chapters = <int, List<(String, int)>>{};
    for (final chapter in this.chapters) {
      final images = chapter.getImages();
      if (images.isNotEmpty) {
        chapters[chapter.number] = images;
      }
    }
    return chapters;
  }

  Future<bool> leaveKudos() async {
    if (_session == null) {
      throw utils.AuthError("Invalid session");
    }
    return await utils.kudos(this, _session!);
  }

  void loadChapters() {
    final chaptersDiv = _soup!.querySelector("#chapters");
    if (chaptersDiv == null) {
      return;
    }

    if (nchapters > 1) {
      for (int n = 1; n <= nchapters; n++) {
        final chapter = chaptersDiv.querySelector("#chapter-$n");
        if (chapter == null) {
          continue;
        }
        final prefaceGroup = chapter.querySelector("div.chapter.preface.group");
        if (prefaceGroup == null) {
          continue;
        }
        final title = prefaceGroup.querySelector("h3.title");
        if (title == null) {
          continue;
        }
        final id = int.parse(
            title.querySelector("a")!.attributes["href"]!.split("/").last);
        chapters.removeWhere((c) => c.id == id);
        final c = Chapter(id, this, session: _session, load: false);
        c.soup = Document.html(chapter.outerHtml);
        chapters.add(c);
      }
    } else {
      chapters.removeWhere((c) => c.id == null);
      final c = Chapter(null, this, session: _session, load: false);
      c.soup = Document.html(chaptersDiv.outerHtml);
      chapters.add(c);
    }
  }

  Future<void> reload({bool shouldLoadChapters = true, String? html}) async {
    if (html != null) {
      _soup = parse(html);
    } else {
      Requester requester = Requester(-1, 60);
      final url =
          "https://archiveofourown.org/works/$id?view_adult=true";
      Response req = await requester.request(url, session: _session);
      _soup = parse(req.data);
    }
    _authors = null;
    _categories = null;
    chapters.clear();
    heading = _soup!.querySelector("h2.heading")?.text;
    if (heading?.contains("Error 404") ?? false) {
      throw utils.InvalidIdError("Cannot find work");
    }

    await loadChapterIds();

    if (shouldLoadChapters) {
      loadChapters();
    }
  }

  /// The work page already contains chapter one. Avoid requesting it again.
  String? get firstChapterHtml =>
      _soup?.querySelector("#chapters div[role='article']")?.innerHtml;

  Future<void> loadChapterIds() async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }

    final document = _soup!;
    // Get all option elements within the specified class
    List<Element> options = document.querySelectorAll('.chapter select[name="selected_id"] option');

    if (options.isEmpty) {
      Chapter chapter = Chapter(null, this, session: _session, soup: document, load: false);
      chapters.add(chapter);
      return;
    }

    for (var option in options) {
      var chapter = Chapter(int.parse(option.attributes['value']!), this, title: option.text, session: _session, load: false);
      chapters.add(chapter);
    }
  }

  Future<Chapter> getChapter(int chapterNumber) async {
    if (!loaded) {
      throw utils.UnloadedError(
          "Work isn't loaded. Have you tried calling Work.reload()?");
    }
    final chapter = chapters[chapterNumber - 1];
    if (!chapter.loaded) {
      await chapter.reload();
    }
    return chapter;
  }


  Future<String> request(String url) async {
    final response = await get(url);
    // if (response.contentLength! > 650000) {
    //   print("This work is very big and might take a very long time to load");
    // }
    return response.data;
  }

  // Future<List<commentClass.Comment>> getComments({int? maximum}) async {
  //   if (!loaded) {
  //     throw utils.UnloadedError(
  //         "Work isn't loaded. Have you tried calling Work.reload()?");
  //   }

  //   final url =
  //       "https://archiveofourown.org/works/$id?page=%d&show_comments=true&view_adult=true&view_full_work=true";
  //   final soup =
  //       parse((await _session!.get(Uri.parse(url.replaceAll('%d', '1')))).body);

  //   final div = soup.querySelector("div#comments_placeholder");
  //   final ol = div?.querySelector("ol.pagination.actions");
  //   final int pages = ol == null
  //       ? 1
  //       : ol
  //           .querySelectorAll("li")
  //           .map((li) => int.tryParse(li.text) ?? 0)
  //           .reduce((previous, current) => previous + current);

  //   final comments = <commentClass.Comment>[];
  //   for (int page = 1; page <= pages; page++) {
  //     if (maximum != null && comments.length >= maximum) {
  //       break;
  //     }

  //     final pageBody = page == 1
  //         ? soup.outerHtml
  //         : (await _session!
  //                 .get(Uri.parse(url.replaceAll("%d", page.toString()))))
  //             .body;
  //     final pageDocument = parse(pageBody);
  //     final ol = pageDocument.querySelector("ol.thread");
  //     if (ol == null) {
  //       continue;
  //     }

  //     for (final li in ol.querySelectorAll("li[role='article']")) {
  //       final id = int.parse(li.attributes["id"]!.split("comment_")[1]);
  //       final header = li.querySelector("h4.heading.byline");
  //       final author = header?.querySelector("a") != null
  //           ? User(header!.querySelector("a")!.text, session: _session, load: false)
  //           : null;
  //       final text = li.querySelector("blockquote")?.text ?? "";

  //       final comment =
  //           commentClass.Comment(id, parent: this, session: _session, load: false);
  //       comment.authenticityToken = authenticityToken;
  //       // comment.author = author;
  //       // comment.text = text;
  //       // comment._thread = null;
  //       comments.add(comment);
  //     }
  //   }
  //   return comments;
  // }

  Future<void> subscribe() async {
    if (_session == null || !_session!.isAuthed) {
      throw utils.AuthError(
          "You can only subscribe to a work using an authenticated session");
    }

    _isSubscribed = true;
    await utils.subscribe(
        subscribable: this, workType: "Work", session: _session! as Session);
  }

  Map<String, dynamic> toJson() {
    return metadata;
  }

  @override
  String toString() {
    try {
      return "<Work [$title]>";
    } catch (e) {
      return "<Work [$id]>";
    }
  }

  Future<void> unsubscribe() async {
    if (!isSubscribed) {
      throw Exception("You are not subscribed to this work");
    }
    if (_session == null || !_session!.isAuthed) {
      throw utils.AuthError(
          "You can only unsubscribe from a work using an authenticated session");
    }
    _isSubscribed = false;
    await utils.subscribe(
        subscribable: this,
        workType: "Work",
        session: _session! as Session,
        unsubscribe: true,
        subId: _subId.toString());
  }

  // Static factory to create a Work instance
  static Future<Work> fromId(int id, {GuestSession? session}) async {
    Work work = Work(id, session: session);
    await work.reload();
    return work;
  }

  static String strFormat(String string) {
    return string.replaceAll(",", "");
  }
}
