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
) async {
  var query = Query();
  query.addField("work_search[query]=${anyField != '' ? anyField : ' '}");
  if (page != 1) {
    query.addField("page=$page");
  }
  if (title != "") {
    query.addField("work_search[title]=$title");
  }
  if (author != "") {
    query.addField("work_search[creators]=$author");
  }
  if (singleChapter) {
    query.addField("work_search[single_chapter]=1");
  }
  if (wordCount != null) {
    query.addField("work_search[word_count]=$wordCount");
  }
  if (language != "") {
    query.addField("work_search[language_id]=$language");
  }
  if (fandoms != "") {
    query.addField("work_search[fandom_names]=$fandoms");
  }
  if (characters != "") {
    query.addField("work_search[character_names]=$characters");
  }
  if (relationships != "") {
    query.addField("work_search[relationship_names]=$relationships");
  }
  if (tags != "") {
    query.addField("work_search[freeform_names]=$tags");
  }
  if (rating != null) {
    query.addField("work_search[rating_ids]=$rating");
  }
  if (hits != null) {
    query.addField("work_search[hits]=$hits");
  }
  if (kudos != null) {
    query.addField("work_search[kudos_count]=$kudos");
  }
  if (crossovers != null) {
    query.addField("work_search[crossover]=${crossovers ? 'T' : 'F'}");
  }
  if (bookmarks != null) {
    query.addField("work_search[bookmarks_count]=$bookmarks");
  }
  if (excludedTags != "") {
    query.addField("work_search[excluded_tag_names]=$excludedTags");
  }
  if (comments != null) {
    query.addField("work_search[comments_count]=$comments");
  }
  if (completionStatus != null) {
    query.addField("work_search[complete]=${completionStatus ? 'T' : 'F'}");
  }
  if (sortColumn != "") {
    query.addField("work_search[sort_column]=$sortColumn");
  }
  if (sortDirection != "") {
    query.addField("work_search[sort_direction]=$sortDirection");
  }
  if (revisedAt != "") {
    query.addField("work_search[revised_at]=$revisedAt");
  }

  var url = "https://archiveofourown.org/works/search?${query.string}";

  Response req;
  if (session == null) {
    req = await requester.request(url);
  } else {
    req = await session.get(url, followRedirects: true);
  }
  if (req.statusCode == 429) {
    throw HTTPError("We are being rate-limited. Try again in a while or reduce the number of requests");
  }
  var body = req.data as String;
  if (body.contains('cf-browser-verification') || body.contains('challenge-platform')) {
    throw Exception('Cloudflare challenge detected. Open AO3 in your browser first.');
  }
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
    );

    var results = soup.querySelector("ol.work.index.group");
    if (results == null) {
      if (soup.querySelectorAll("p").any((p) => p.text.contains("No results found"))) {
        this.results = [];
        totalResults = 0;
        pages = 0;
        return;
      }
      results = soup.querySelector("ol.group.index");
      if (results == null) {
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
    var mainDiv = soup.querySelector("div.works-search.region#main");
    totalResults = int.parse(mainDiv!.querySelector("h3.heading")!.text.replaceAll(",", "").replaceAll(".", "").trim().split(" ")[0]);
    pages = (totalResults / 20).ceil();
  }
}