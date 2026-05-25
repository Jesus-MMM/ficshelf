import 'dart:typed_data';

import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';

import 'common.dart';
import 'requester.dart';
import 'session.dart';
import 'work.dart';

class User {
  final String username;
  GuestSession? session;
  late Document? _soupWorks;
  late Document? _soupProfile;
  late Document? _soupBookmarks;
  List<Work>? _works;
  List<Work>? _bookmarks;
  String? authenticityToken;

  User(this.username, {GuestSession? session, bool load = true}) {
    if (load) {
      reload();
    }
  }

  String get bio {
    final document = parse(_soupProfile!);
    final div = document.querySelector("div.bio.module");
    final blockquote = div?.querySelector("blockquote.userstuff");
    return blockquote?.text ?? "";
  }

  int get bookmarks {
    final document = parse(_soupBookmarks!);
    final div = document.querySelector("div.bookmarks-index.dashboard.filtered.region");
    final h2Text = div!.querySelector("h2")!.text;
    final count = h2Text.split(" ")[4];
    return int.parse(count.replaceAll(",", ""));
  }

  int? get id {
    final document = parse(_soupProfile!);
    final input = document.querySelector("#subscription_subscribable_id");
    return input != null ? int.parse(input.attributes["value"]!) : null;
  }

  bool get isSubscribed {
    final document = parse(_soupProfile!);
    final input = document.querySelector('input[name="commit"][value="Unsubscribe"]');
    return input != null;
  }

  bool get loaded {
    return _soupProfile != null;
  }

  int? get subId {
    if (!isSubscribed) {
      throw Exception("You are not subscribed to this user");
    }
    final document = parse(_soupProfile!);
    final form = document.querySelector("div.primary.header.module form");
    final id = form!.attributes["action"]!.split("/").last;
    return int.parse(id);
  }

  String get url {
    return "https://archiveofourown.org/users/$username";
  }

  int? get userId {
    final document = parse(_soupProfile!);
    final input = document.querySelector('input[name="subscription[subscribable_id]"]');
    if (input == null) {
      throw Exception("Couldn't fetch user ID");
    }
    return int.parse(input.attributes["value"]!);
  }

  int get workPages {
    return _worksPages;
  }

  int get works {
    final document = parse(_soupWorks!);
    final div = document.querySelector("div.works-index.dashboard.filtered.region");
    final h2Text = div!.querySelector("h2")!.text;
    final count = h2Text.split(" ")[4];
    return int.parse(count.replaceAll(",", ""));
  }

  int get _bookmarksPages {
    final document = parse(_soupBookmarks!);
    final pages = document.querySelector("ol[title='pagination']");
    if (pages == null) {
      return 1;
    }
    int maxPage = 1;
    for (final li in pages.querySelectorAll("li")) {
      final text = li.text;
      if (text.isNotEmpty && int.tryParse(text) != null) {
        maxPage = int.parse(text);
      }
    }
    return maxPage;
  }

  int get _worksPages {
    final document = parse(_soupWorks!);
    final pages = document.querySelector("ol[title='pagination']");
    if (pages == null) {
      return 1;
    }
    int maxPage = 1;
    for (final li in pages.querySelectorAll("li")) {
      final text = li.text;
      if (text.isNotEmpty && int.tryParse(text) != null) {
        maxPage = int.parse(text);
      }
    }
    return maxPage;
  }

  @override
  bool operator ==(Object other) {
    return other is User && other.username == username;
  }

  Future<Response> get(String url) async{
    Requester requester = Requester(-1, 60);
    if (session == null) {
      return await requester.request(url);
    } else {
      // todo: implement session
      return await requester.request(url);
    }
  }

  // Return a tuple with the name of the image and the image itself
  
  Future<(String, Uint8List)> getAvatar() async {
    final icon = _soupProfile!.getElementsByClassName("icon").first;
    final src = icon.querySelector("img")!.attributes["src"]!;
    final name = src.split("/").last.split("?").first;
    final imgResponse = await get(src);
    final img = imgResponse.data as Uint8List;
    return (name, img);
  }

  Future<List<Work>> getBookmarks({bool useThreading = false}) async {
    if (_bookmarks == null) {
      _bookmarks = [];
      for (int page = 1; page <= _bookmarksPages; page++) {
        await _loadBookmarks(page: page);
      }
    }
    return _bookmarks!;
  }

  Future<List<Work>> getWorks({bool useThreading = false}) async {
    if (_works == null) {
      _works = [];
      for (int page = 1; page <= _worksPages; page++) {
        await _loadWorks(page: page);
      }
    }
    return _works!;
  }

  Future<void> reload() async {
    _soupWorks = null;
    _soupProfile = null;
    _soupBookmarks = null;
    _works = null;
    _bookmarks = null;

    final reqWorks = await requestWorks(username);
    final reqProfile = await requestProfile(username);
    final reqBookmarks = await requestBookmarks(username);

    _soupWorks = reqWorks;
    _soupProfile = reqProfile;
    _soupBookmarks = reqBookmarks;
  }

  Future<Document> request(String url) async{
    Response req = await get(url);
    return parse(req.data);
  }

  Future<Document> requestBookmarks(String username) async {
    final document = await request("https://archiveofourown.org/users/$username/bookmarks");
     // Find the meta tag with name="csrf-token"
    var token = document.querySelector('meta[name="csrf-token"]');
    // Set the authenticity token if found
    if (token != null) {
      authenticityToken = token.attributes['content'];
    }
    return document;
  }

  Future<Document> requestProfile(String username) async {
    final document = await request("https://archiveofourown.org/users/$username/profile");
     // Find the meta tag with name="csrf-token"
    var token = document.querySelector('meta[name="csrf-token"]');
    // Set the authenticity token if found
    if (token != null) {
      authenticityToken = token.attributes['content'];
    }
   return document;
  }

  Future<Document> requestWorks(String username) async {
    final document = await request("https://archiveofourown.org/users/$username/works");
    // Find the meta tag with name="csrf-token"
    var token = document.querySelector('meta[name="csrf-token"]');
    // Set the authenticity token if found
    if (token != null) {
      authenticityToken = token.attributes['content'];
    }
    return document;
  }

  void setSession(Session session) {
    session = session;
  }

  Future<void> subscribe() async {
    // Implement subscribe functionality
  }

  @override
  String toString() {
    return "<User [$username]>";
  }

  Future<void> unsubscribe() async {
    // Implement unsubscribe functionality
  }

  Future<void> _loadBookmarks({int page = 1}) async {
    final document = await request("https://archiveofourown.org/users/$username/bookmarks?page=$page",
    );

    final ol = document.querySelector("ol.bookmark.index.group");

    for (final work in ol!.querySelectorAll("li[role='article']")) {
      if (work.querySelector("h4") != null) {
        _bookmarks!.add(getWorkFromBanner(work));
      }
    }
  }

  Future<void> _loadWorks({int page = 1}) async {
    final document = await request("https://archiveofourown.org/users/$username/works?page=$page");

    final ol = document.querySelector("ol.work.index.group");

    for (final work in ol!.querySelectorAll("li[role='article']")) {
      if (work.querySelector("h4") != null) {
        _works!.add(getWorkFromBanner(work));
      }
    }
  }

  static String strFormat(String string) {
    return string.replaceAll(",", "");
  }
}