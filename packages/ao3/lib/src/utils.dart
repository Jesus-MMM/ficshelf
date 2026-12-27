import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:intl/intl.dart';

import 'common.dart';
import 'requester.dart';
import 'session.dart';
import 'work.dart';
// import 'comment.dart';

const String ao3AuthErrorUrl = "https://archiveofourown.org/auth_error";

List<String>? _fandoms;
List<Map<String, String>> _languages = [];

DateTime parseDate(String dateString, {String formatString = "dd MMM yyyy"}) {
  DateFormat format = DateFormat(formatString);
  DateTime dateTime = format.parse(dateString);
  return dateTime;
}

Future<void> bookmark({
  required dynamic bookmarkable, // Work/Series
  Session? session,
  String notes = '',
  List<String>? tags,
  List<String>? collections,
  bool private = true,
  bool recommend = false,
  String? pseud,
}) async {
  session ??= bookmarkable.session;
  if (!session!.isAuthed) {
    throw AuthError('Invalid session');
  }

  String? at = await session.getAuthenticityToken();
  // if (bookmarkable.authenticityToken != null) {
  //   at = bookmarkable.authenticityToken!;
  // } else {
  //   at = session.authenticityToken!;
  // }

  tags ??= [];
  collections ??= [];

  final pseudId = await getPseudId(bookmarkable, session, pseud);
  if (pseudId == null) {
    throw PseudError('Couldn\'t find your pseud\'s id');
  }

  final data = {
    'authenticity_token': at,
    'bookmark[pseud_id]': pseudId,
    'bookmark[tag_string]': tags.join(','),
    'bookmark[collection_names]': collections.join(','),
    'bookmark[private]': private ? '1' : '0',
    'bookmark[rec]': recommend ? '1' : '0',
    'commit': 'Create',
  };

  if (notes.isNotEmpty) {
    data['bookmark[bookmarker_notes]'] = notes;
  }

  final url = urlJoin(bookmarkable.url, ['bookmarks']);

  final response =
      await session.post(url, queryParameters: data, followRedirects: false);
  handleBookmarkErrors(response);
}

Future<void> collect({
  required dynamic collectable, // Work/Series
  required GuestSession? session,
  List<String>? collections,
}) async {
  session = session ?? collectable.session;
  if (session == null || !session.isAuthed) {
    throw AuthError('Invalid session');
  }

  final at = collectable.authenticityToken ?? session.authenticityToken;
  collections ??= [];

  final data = {
    'authenticity_token': at,
    'collection_names': collections.join(','),
    'commit': 'Add',
  };

  final url = urlJoin(collectable.url, ['collection_items']);

  //todo: set allow_redirect to false for this request. Might need to change the session.post method
  final response = await session.post(url, data: data);

  if (response.statusCode == 302) {
    if (response.headers['location'] == ao3AuthErrorUrl) {
      throw AuthError(
          'Invalid authentication token. Try calling session.refreshAuthToken()');
    }
  } else if (response.statusCode == 200) {
    final document = parse(response.data);
    final noticeDiv = document.querySelector('div.notice');
    final errorDiv = document.querySelector('div.error');

    if (errorDiv == null && noticeDiv == null) {
      throw UnexpectedResponseError('An unknown error occurred');
    }

    if (errorDiv != null) {
      final errors =
          errorDiv.querySelectorAll('ul').map((e) => e.text).toList();

      if (errors.isEmpty) {
        throw CollectError('An unknown error occurred');
      }

      throw CollectError(
          'We couldn\'t add your submission to the following collection(s): ${errors.join(' ')}');
    }
  } else {
    throw UnexpectedResponseError(
        'Unexpected HTTP status code received (${response.statusCode})');
  }
}

Future<void> deleteBookmark(int bookmarkId, GuestSession session,
    {String? authToken}) async {
  if (!session.isAuthed) {
    throw AuthError('Invalid session');
  }

  final data = {
    'authenticity_token': authToken ?? session.authenticityToken,
    '_method': 'delete',
  };

  final url = 'https://archiveofourown.org/bookmarks/$bookmarkId';
  final response =
      await session.delete(url, data: data, followRedirects: false, headers: {
    'Accept': '*/*',
    'Content-Type': 'application/x-www-form-urlencoded',
  });
  handleBookmarkErrors(response);
}

List<Map<String, String>> getLanguages() {
  return _languages;
}

Future<String?> getPseudId(
    dynamic ao3Object, GuestSession? session, String? specifiedPseud) async {
  session ??= ao3Object.session;
  if (session == null || !session.isAuthed) {
    throw AuthError('Invalid session');
  }

  final document = await session.request(ao3Object.url, followRedirects: true);
  final pseud = document.querySelector('input[name*="[pseud_id]"]');

  if (pseud == null) {
    final select = document.querySelector('select[name*="[pseud_id]"]');
    if (select == null) {
      return null;
    }

    String? pseudId;
    if (specifiedPseud != null) {
      for (final option in select.querySelectorAll('option')) {
        if (option.text == specifiedPseud) {
          pseudId = option.attributes['value'];
          break;
        }
      }
    } else {
      for (final option in select.querySelectorAll('option')) {
        if (option.attributes.containsKey('selected') &&
            option.attributes['selected'] == 'selected') {
          pseudId = option.attributes['value'];
          break;
        }
      }
    }

    return pseudId;
  } else {
    return pseud.attributes['value'];
  }
}

void handleBookmarkErrors(Response response) {
  print(response.data.toString());
  if (response.statusCode == 302) {
    if (response.headers['location'] == ao3AuthErrorUrl) {
      throw AuthError(
          'Invalid authentication token. Try calling session.refreshAuthToken()');
    }
  } else if (response.statusCode == 200) {
    final document = parse(response.data);
    final errorDiv = document.querySelector('div#error.error');

    if (errorDiv == null) {
      throw UnexpectedResponseError('An unknown error occurred');
    }

    final errors = errorDiv.querySelectorAll('li').map((e) => e.text).toList();

    if (errors.isEmpty) {
      throw BookmarkError('An unknown error occurred');
    }

    throw BookmarkError('Error(s) creating bookmark: ${errors.join(' ')}');
  } else {
    throw UnexpectedResponseError(
        'Unexpected HTTP status code received (${response.statusCode})');
  }
}

// Future<Response> comment({
//   required dynamic commentable, // Work/Chapter
//   required String commentText,
//   required Session session,
//   bool fullwork = false,
//   String? commentId,
//   String email = '',
//   String name = '',
//   String? pseud,
// }) async {
//   String at;
//   if (commentable.authenticityToken != null) {
//     at = commentable.authenticityToken;
//   } else {
//     at = session.authenticityToken!;
//   }
//   final headers = {
//     'x-requested-with': 'XMLHttpRequest',
//     'x-newrelic-id': 'VQcCWV9RGwIJVFFRAw==',
//     'x-csrf-token': at,
//   };

//   final data = {
//     if (fullwork) 'work_id': commentable.id.toString(),
//     if (!fullwork) 'chapter_id': commentable.id.toString(),
//     if (commentId != null) 'comment_id': commentId,
//   };

//   if (session.isAuthed) {
//     // final referer = fullwork
//     //     ? 'https://archiveofourown.org/works/${commentable.id}'
//     //     : 'https://archiveofourown.org/chapters/${commentable.id}';

//     final pseudId = await getPseudId(commentable, session, pseud);
//     if (pseudId == null) {
//       throw PseudError('Couldn\'t find your pseud\'s id');
//     }

//     data.addAll({
//       'authenticity_token': at,
//       'comment[pseud_id]': pseudId,
//       'comment[comment_content]': commentText,
//     });
//   } else {
//     if (email.isEmpty || name.isEmpty) {
//       throw ArgumentError('You need to specify both an email and a name!');
//     }

//     data.addAll({
//       'authenticity_token': at,
//       'comment[email]': email,
//       'comment[name]': name,
//       'comment[comment_content]': commentText,
//     });
//   }

//   final response = await session.post(
//     Uri.parse('https://archiveofourown.org/comments.js'),
//     data,
//     headers: headers,
//   );

//   if (response.statusCode == 429) {
//     throw HTTPError('We are being rate-limited. Try again in a while or reduce the number of requests');
//   } else if (response.statusCode == 404) {
//     if (response.body.isEmpty) {
//       throw InvalidIdError('Invalid ${fullwork ? 'work ID' : 'chapter ID'}');
//     }
//   } else if (response.statusCode == 422) {
//     final json = jsonDecode(response.body);
//     if (json.containsKey('errors')) {
//       if (json['errors'].containsKey('auth_error')) {
//         throw AuthError('Invalid authentication token. Try calling session.refreshAuthToken()');
//       }
//     }
//     throw UnexpectedResponseError('Unexpected JSON received:\n${json.toString()}');
//   } else if (response.statusCode == 200) {
//     throw DuplicateCommentError('You have already left this comment here');
//   }

//   throw UnexpectedResponseError('Unexpected HTTP status code received (${response.statusCode})');
// }

// Future<void> deleteComment(Comment comment, Session session) async {
//   if (!session.isAuthed) {
//     throw HTTPError('You don\'t have permission to do this');
//   }

//   String at;
//   if (comment.authenticityToken != null) {
//     at = comment.authenticityToken!;
//   } else {
//     at = session.authenticityToken!;
//   }

//   final data = {
//     'authenticity_token': at,
//     '_method': 'delete',
//   };

//   final response = await session.post(
//     Uri.parse('https://archiveofourown.org/comments/${comment.id}'),
//     data,
//   );

//   if (response.statusCode == 429) {
//     throw HTTPError('We are being rate-limited. Try again in a while or reduce the number of requests');
//   } else {
//     final document = parse(response.body);
//     final title = document.querySelector('title')?.text.toLowerCase() ?? '';
//     if (title.contains('auth error')) {
//       throw AuthError('Invalid authentication token. Try calling session.refreshAuthToken()');
//     } else {
//       final error = document.querySelector('#main')?.text ?? '';
//       if (error.toLowerCase().contains('you don\'t have permission')) {
//         throw HTTPError('You don\'t have permission to do this');
//       }
//     }
//   }
// }

Future<bool> kudos(Work work, GuestSession session) async {
  String at;
  if (work.authenticityToken != null) {
    at = work.authenticityToken!;
  } else {
    at = session.authenticityToken!;
  }

  final data = {
    'authenticity_token': at,
    'kudo[commentable_id]': work.id.toString(),
    'kudo[commentable_type]': 'Work',
  };

  final headers = {
    'x-csrf-token': at,
    'x-requested-with': 'XMLHttpRequest',
    'referer': 'https://archiveofourown.org/work/${work.id}',
  };

  final response = await session.post(
    'https://archiveofourown.org/kudos.js',
    data: data,
    headers: headers,
  );

  if (response.statusCode == 429) {
    throw HTTPError(
        'We are being rate-limited. Try again in a while or reduce the number of requests');
  } else if (response.statusCode == 201) {
    return true; // Success
  } else if (response.statusCode == 422) {
    final json = jsonDecode(response.data);
    if (json.containsKey('errors')) {
      if (json['errors'].containsKey('auth_error')) {
        throw AuthError(
            'Invalid authentication token. Try calling session.refreshAuthToken()');
      } else if (json['errors'].containsKey('user_id') ||
          json['errors'].containsKey('ip_address')) {
        return false; // User has already left kudos
      } else if (json['errors'].containsKey('no_commentable')) {
        throw InvalidIdError('Invalid ID');
      }
    }
    throw UnexpectedResponseError(
        'Unexpected JSON received:\n${json.toString()}');
  } else {
    throw UnexpectedResponseError(
        'Unexpected HTTP status code received (${response.statusCode})');
  }
}

void limitRequests({bool limit = true}) {
  if (limit) {
    requester.setRqtw(12);
  } else {
    requester.setRqtw(-1);
  }
}

Future<void> loadFandoms() async {
  // Resolving the package's Uri and getting Directory only once.
  final dirUri =
      await Isolate.resolvePackageUri(Uri.parse('package:ao3_client/ao3.dart'));
  final fandomPath =
      path.join(path.dirname(path.fromUri(dirUri)), 'resources', 'fandoms');
  var directory = Directory(fandomPath);

  // Throw exception if directory not exists.
  if (!directory.existsSync()) {
    throw FileSystemException(
        'No fandom resources have been downloaded. Try AO3.extra.download()');
  }

  // Obtaining the list of files only once
  var files = directory.listSync().whereType<File>();

  // Use Future.wait to allow Flutter to parallelize the read + parse operations.
  _fandoms = [];
  await Future.wait(files.map((file) async {
    final fandoms = jsonDecode(await file.readAsString());
    _fandoms!.addAll(List<String>.from(fandoms as List));
  }));
}

Future<void> loadLanguages() async {
  // Resolving package URI
  final dirUri =
      await Isolate.resolvePackageUri(Uri.parse('package:ao3_client/ao3.dart'));

  final languagePath =
      path.join(path.dirname(path.fromUri(dirUri)), 'resources', 'languages');

  final languageDir = Directory(languagePath);
  // Checking if directory exists
  if (!languageDir.existsSync()) {
    throw FileSystemException(
        'No language resources have been downloaded. Try AO3.extra.download()');
  }

  _languages = [];
  // Fetching each individual language file
  for (final file in languageDir.listSync().whereType<File>()) {
    List<dynamic> languages = jsonDecode(await file.readAsString());

    var languageMaps = languages.map<Map<String, String>>((dynamicItem) {
      // Parsing dynamic item into required map of String,String
      Map<dynamic, dynamic> item = dynamicItem as Map<dynamic, dynamic>;

      var stringMap = <String, String>{};

      for (var entry in item.entries) {
        stringMap[entry.key.toString()] = entry.value.toString();
      }
      return stringMap;
    }).toList();

    _languages.addAll(languageMaps);
  }
}

Future<List<Map<String, String>>> searchFandom(String fandomString) async {
  if (fandomString.isEmpty) {
    return [];
  }
  final fandomUrl =
      "https://archiveofourown.org/autocomplete/fandom?term=$fandomString";
  final response =
      await requester.request(fandomUrl, headers: {"Accept": "*/*"});

  List<Map<String, String>> fandoms = [];
  for (dynamic fandom in response.data) {
    fandoms.add(Map<String, String>.from(fandom));
  }
  return fandoms;
}

Future<List<Map<String, String>>> searchTags(String tagString) async {
  if (tagString.isEmpty) {
    return [];
  }
  final tagUrl = "https://archiveofourown.org/autocomplete/tag?term=$tagString";
  final response = await requester.request(tagUrl, headers: {"Accept": "*/*"});

  List<Map<String, String>> tags = [];
  for (dynamic tag in response.data) {
    tags.add(Map<String, String>.from(tag));
  }
  return tags;
}

Future<List<Map<String, String>>> searchRelationship(
    String relationshipString) async {
  if (relationshipString.isEmpty) {
    return [];
  }
  final relationshipUrl =
      "https://archiveofourown.org/autocomplete/relationship?term=$relationshipString";
  final response =
      await requester.request(relationshipUrl, headers: {"Accept": "*/*"});

  List<Map<String, String>> relationships = [];
  for (dynamic relationship in response.data) {
    relationships.add(Map<String, String>.from(relationship));
  }
  return relationships;
}

void setRqtw(int value) {
  requester.setRqtw(value);
}

void setTimew(int value) {
  requester.setTimew(value);
}

Future<void> subscribe({
  required dynamic subscribable, // Work/Series/User
  required String workType,
  Session? session,
  bool unsubscribe = false,
  String? subId,
}) async {
  session ??= subscribable.session;
  // if session is null or not authed, throw an error
  if (session == null || !session.isAuthed) {
    throw AuthError('Invalid session');
  }

  String? at = await session.getAuthenticityToken();

  final data = {
    'authenticity_token': at,
    'subscription[subscribable_id]': subscribable.id.toString(),
    'subscription[subscribable_type]': workType,
  };

  String url =
      'https://archiveofourown.org/users/${session.username}/subscriptions';
  if (unsubscribe) {
    if (subId == null) {
      throw InvalidIdError('When unsubscribing, subId cannot be null');
    }
    url += '/$subId';
    data['_method'] = 'delete';
    await session.delete(url, data: data, followRedirects: false, headers: {
      'Accept': '*/*',
      'Content-Type': 'application/x-www-form-urlencoded',
    });
    return;
  }

  final response = await session
      .post(url, queryParameters: data, followRedirects: false, headers: {
    'Accept': '*/*',
    'Content-Type': 'application/x-www-form-urlencoded',
  });

  if (response.statusCode != 302 ||
      response.headers['location']![0] == ao3AuthErrorUrl) {
    throw response.headers['location']![0] == ao3AuthErrorUrl
        ? AuthError(
            'Invalid authentication token. Try calling session.refreshAuthToken()')
        : InvalidIdError('Invalid ID / workType');
  }
}

int wordCount(String text) {
  final words = text.split(RegExp(r'[ \n\t]+'));
  return words.where((word) => word.isNotEmpty).length;
}

int? workIdFromUrl(String url) {
  final splitUrl = url.split('/');
  final index = splitUrl.indexWhere((part) => part == 'works');
  if (index == -1) {
    return null;
  }
  if (splitUrl.length >= index + 1) {
    final workId = splitUrl[index + 1].split('?')[0];
    if (RegExp(r'^\d+$').hasMatch(workId)) {
      return int.parse(workId);
    }
  }
  return null;
}

class AuthError implements Exception {
  final String message;
  List<String> errors = [];
  AuthError(this.message, [this.errors = const []]);
}

class BookmarkError implements Exception {
  final String message;
  List<String> errors = [];
  BookmarkError(this.message, [this.errors = const []]);
}

class CollectError implements Exception {
  final String message;
  List<String> errors = [];
  CollectError(this.message, [this.errors = const []]);
}

class Constraint {
  final int? lowerBound;
  final int? upperBound;

  Constraint({this.lowerBound = 0, this.upperBound});

  @override
  String toString() {
    if (lowerBound == 0) {
      return '<$upperBound';
    } else if (upperBound == null) {
      return '>$lowerBound';
    } else if (upperBound == lowerBound) {
      return lowerBound.toString();
    } else {
      return '$lowerBound-$upperBound';
    }
  }
}

class DownloadError implements Exception {
  final String message;
  List<String> errors = [];
  DownloadError(this.message, [this.errors = const []]);
}

class DuplicateCommentError implements Exception {
  final String message;
  List<String> errors = [];
  DuplicateCommentError(this.message, [this.errors = const []]);
}

class HTTPError implements Exception {
  final String message;
  List<String> errors = [];
  HTTPError(this.message, [this.errors = const []]);
}

class InvalidIdError implements Exception {
  final String message;
  List<String> errors = [];
  InvalidIdError(this.message, [this.errors = const []]);
}

class LoginError implements Exception {
  final String message;
  List<String> errors = [];
  LoginError(this.message, [this.errors = const []]);
}

class PseudError implements Exception {
  final String message;
  List<String> errors = [];
  PseudError(this.message, [this.errors = const []]);
}

class Query {
  final List<String> fields = [];

  String get string => fields.join('&');

  void addField(String text) {
    fields.add(text);
  }
}

class UnexpectedResponseError implements Exception {
  final String message;
  List<String> errors = [];
  UnexpectedResponseError(this.message, [this.errors = const []]);
}

class UnloadedError implements Exception {
  final String message;
  List<String> errors = [];
  UnloadedError(this.message, [this.errors = const []]);
}
