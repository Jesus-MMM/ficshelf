import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';

import 'common.dart';
import 'requester.dart';
import 'session.dart';
import 'utils.dart';
import 'work.dart';

const ASCENDING = "asc";
const AUTHOR = "authors_to_sort_on";
const BEST_MATCH = "_score";
const BOOKMARKS = "bookmarks_count";
const COMMENTS = "comments_count";
const DATE_POSTED = "created_at";
const DATE_UPDATED = "revised_at";
const DEFAULT = "_score";
const DESCENDING = "desc";
const HITS = "hits";
const KUDOS = "kudos_count";
const RATING = "rating_ids";

const TITLE = "title_to_sort_on";
const WORD_COUNT = "word_count";

Future<Document> search(
    String anyField,
    String title,
    String author,
    bool singleChapter,
    Constraint? wordCount,
    String language,
    String fandoms,
    int? rating,
    Constraint? hits,
    Constraint? kudos,
    bool? crossovers,
    Constraint? bookmarks,
    String excludedTags,
    Constraint? comments,
    bool? completionStatus,
    int page,
    String sortColumn,
    String sortDirection,
    String revisedAt,
    GuestSession? session,
    String characters,
    String relationships,
    String tags,
    Future<String> Function(String url)? fetchHtml,
    [int? category]) async {
  final params = <String, String>{};
  if (anyField.isNotEmpty || title.isEmpty) {
    params['work_search[query]'] = anyField;
  }
  if (page != 1) {
    params['page'] = "$page";
  }
  if (title != "") {
    params['work_search[title]'] = title;
  }
  if (author != "") {
    params['work_search[creators]'] = author;
  }
  if (singleChapter) {
    params['work_search[single_chapter]'] = "1";
  }
  if (wordCount != null) {
    params['work_search[word_count]'] = "$wordCount";
  }
  if (language != "") {
    params['work_search[language_id]'] = language;
  }
  if (fandoms != "") {
    params['work_search[fandom_names]'] = fandoms;
  }
  if (characters != "") {
    params['work_search[character_names]'] = characters;
  }
  if (relationships != "") {
    params['work_search[relationship_names]'] = relationships;
  }
  if (tags != "") {
    params['work_search[freeform_names]'] = tags;
  }
  if (category != null) params['work_search[category_ids][]'] = '$category';
  if (rating != null) {
    params['work_search[rating_ids]'] = "$rating";
  }
  if (hits != null) {
    params['work_search[hits]'] = "$hits";
  }
  if (kudos != null) {
    params['work_search[kudos_count]'] = "$kudos";
  }
  if (crossovers != null) {
    params['work_search[crossover]'] = crossovers ? 'T' : 'F';
  }
  if (bookmarks != null) {
    params['work_search[bookmarks_count]'] = "$bookmarks";
  }
  if (excludedTags != "") {
    params['work_search[excluded_tag_names]'] = excludedTags;
  }
  if (comments != null) {
    params['work_search[comments_count]'] = "$comments";
  }
  if (completionStatus != null) {
    params['work_search[complete]'] = completionStatus ? 'T' : 'F';
  }
  if (sortColumn != "") {
    params['work_search[sort_column]'] = sortColumn;
  }
  if (sortDirection != "") {
    params['work_search[sort_direction]'] = sortDirection;
  }
  if (revisedAt != "") {
    params['work_search[revised_at]'] = revisedAt;
  }

  // Encode each value separately: titles can contain &, +, # and =.
  final url =
      Uri.https('archiveofourown.org', '/works/search', params).toString();

  if (fetchHtml != null) {
    print('[AO3 Search] Using custom fetchHtml for URL: $url');
    var body = await fetchHtml(url);
    if (body.startsWith('__FETCH_ERROR__:')) {
      throw Exception('Search fetch failed: $body');
    }
    if (body.contains('cf-browser-verification') ||
        body.contains('challenge-platform')) {
      print('[AO3 Search] CLOUDFLARE DETECTED via fetchHtml.');
      throw Exception(
          'Cloudflare challenge detected. Open AO3 in your browser first.');
    }
    print('[AO3 Search] fetchHtml OK. Body length: ${body.length}');
    var soup = parse(body);
    return soup;
  }

  Response req;
  if (session == null) {
    req = await requester.request(url);
  } else {
    req = await session.get(url, followRedirects: true);
  }
  if (req.statusCode == 429) {
    throw HTTPError(
        "We are being rate-limited. Try again in a while or reduce the number of requests");
  }
  if (req.statusCode == 525 || req.statusCode == 403 || req.statusCode == 503) {
    var bodyPreview = (req.data as String?).toString();
    print(
        '[AO3 Search] Cloudflare error ${req.statusCode}. Body preview: ${bodyPreview.length > 500 ? bodyPreview.substring(0, 500) : bodyPreview}');
    throw Exception(
        'Cloudflare blocked the request (status ${req.statusCode}). Complete the Cloudflare challenge and try again.');
  }
  var body = req.data as String;
  if (body.contains('cf-browser-verification') ||
      body.contains('challenge-platform')) {
    print('[AO3 Search] CLOUDFLARE DETECTED. First 1500 chars of HTML:');
    print(body.substring(0, body.length < 1500 ? body.length : 1500));
    throw Exception(
        'Cloudflare challenge detected. Open AO3 in your browser first.');
  }
  print(
      '[AO3 Search] No Cloudflare. First 500 chars: ${body.substring(0, body.length < 500 ? body.length : 500)}');
  var soup = parse(body);
  return soup;
}

class Search {
  String anyField;
  String title;
  String author;
  bool singleChapter;
  Constraint? wordCount;
  String language;
  String fandoms;
  int? rating;
  Constraint? hits;
  Constraint? kudos;
  bool? crossovers;
  Constraint? bookmarks;
  int? category;
  String excludedTags;
  Constraint? comments;
  bool? completionStatus;
  int page;
  String sortColumn;
  String sortDirection;
  String revisedAt;
  String characters;
  String relationships;
  String tags;
  GuestSession? session;
  Future<String> Function(String url)? fetchHtml;

  late List<Work> results;

  late int pages;
  late int totalResults;
  Search({
    this.anyField = "",
    this.title = "",
    this.author = "",
    this.singleChapter = false,
    this.wordCount,
    this.language = "",
    this.fandoms = "",
    this.rating,
    this.hits,
    this.kudos,
    this.crossovers,
    this.bookmarks,
    this.category,
    this.excludedTags = "",
    this.comments,
    this.completionStatus,
    this.page = 1,
    this.sortColumn = "",
    this.sortDirection = "",
    this.revisedAt = "",
    this.characters = "",
    this.relationships = "",
    this.tags = "",
    this.session,
    this.fetchHtml,
  }) {
    results = [];
    pages = 0;
    totalResults = 0;
  }

  Future<void> update() async {
    var soup = await search(
      anyField,
      title,
      author,
      singleChapter,
      wordCount,
      language,
      fandoms,
      rating,
      hits,
      kudos,
      crossovers,
      bookmarks,
      excludedTags,
      comments,
      completionStatus,
      page,
      sortColumn,
      sortDirection,
      revisedAt,
      session,
      characters,
      relationships,
      tags,
      fetchHtml,
      category,
    );

    var results = soup.querySelector("ol.work.index.group");
    if (results == null) {
      if (soup
          .querySelectorAll("p")
          .any((p) => p.text.contains("No results found"))) {
        this.results = [];
        totalResults = 0;
        pages = 0;
        return;
      }
      results = soup.querySelector("ol.group.index");
      if (results == null) {
        final title = soup.querySelector("title");
        final bodyEl = soup.querySelector("body");
        final bodyText = bodyEl?.text;
        print(
            '[AO3 Search] No results list found. Dumping page title + first 800 chars:');
        print('Title: ${title?.text ?? "N/A"}');
        print(
            'Body start: ${bodyText != null ? (bodyText.length > 800 ? bodyText.substring(0, 800) : bodyText) : "N/A"}');
        this.results = [];
        totalResults = 0;
        pages = 0;
        return;
      }
    }

    List<Work> works = [];
    for (var work in results.querySelectorAll("li[role='article']")) {
      if (work.querySelector("h4") == null) {
        continue;
      }

      Work newWork = getWorkFromBanner(work);
      newWork.session = session;

      works.add(newWork);
    }

    this.results = works;
    final heading = soup.querySelector('#main h3.heading')?.text ?? '';
    final count =
        RegExp(r'([\d,.]+)\s+(?:Found|Works?|Results?)\b', caseSensitive: false)
                .firstMatch(heading)?[1] ??
            RegExp(r'^\s*([\d,.]+)').firstMatch(heading)?[1];
    final digits = count?.replaceAll(RegExp(r'[,.]'), '');
    totalResults =
        int.tryParse(digits ?? '') ?? ((page - 1) * 20 + works.length);
    pages = (totalResults / 20).ceil();
  }
}
