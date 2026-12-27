import 'package:ao3_client/ao3.dart';
import 'package:intl/intl.dart';
// import 'series.dart';

Work getWorkFromBanner(dynamic work,{GuestSession? session}) {
  final authors = <User>[];
  String? workName;
  int? workId;

    for (final a in work.querySelector('h4').querySelectorAll('a')) {
      if (a.attributes.containsKey('rel')) {
        if (a.attributes['rel']!.contains('author')) {
          authors.add(User(a.text, load: false));
          print(authors);
        }
      } else if (a.attributes['href']!.startsWith('/works')) {
        workName = a.text;
        print(a.attributes['href']!);
        print(workName);
        workId = workIdFromUrl(a.attributes['href']!);
      }
    }


  final newWork = Work(workId!, session: session);

  final fandoms = <String>[];
  try {
    for (final a in work.querySelector('h5.fandoms')!.querySelectorAll('a')) {
      fandoms.add(a.text);
    }
  } catch (e) {
    // Handle AttributeError
  }

  final warnings = <String>[];
  final relationships = <String>[];
  final characters = <String>[];
  final freeforms = <String>[];
  try {
    for (final li in work.querySelector('.tags')!.querySelectorAll('li')) {
      if (li.classes.contains('warnings')) {
        warnings.add(li.text);
      } else if (li.classes.contains('relationships')) {
        relationships.add(li.text);
      } else if (li.classes.contains('characters')) {
        characters.add(li.text);
      } else if (li.classes.contains('freeforms')) {
        freeforms.add(li.text);
      }
    }
  } catch (e) {
    // Handle AttributeError
  }

  String? rating;
  List<String>? categories;
  final reqTags = work.querySelector('.required-tags');
  if (reqTags != null) {
    final ratingElement = reqTags.querySelector('.rating');
    if (ratingElement != null) {
      rating = ratingElement.text;
    }
    final categoriesElement = reqTags.querySelector('.category');
    if (categoriesElement != null) {
      categories = categoriesElement.text.split(', ');
    }
  }

  String? summary;
  final summaryElement = work.querySelector('.userstuff.summary');
  if (summaryElement != null) {
    summary = summaryElement.text;
  }

  // final series = <Series>[];
  // final seriesList = work.querySelector('.series');
  // if (seriesList != null) {
  //   for (final a in seriesList.querySelectorAll('a')) {
  //     final seriesId = int.parse(path.basename(a.attributes['href']!));
  //     final seriesName = a.text;
  //     final s = Series(seriesId, load: false);
  //     s.name = seriesName;
  //     series.add(s);
  //   }
  // }

  String? language;
  int? words;
  int? bookmarks;
  int? chapters;
  int? expectedChapters;
  int? hits;
  bool? restricted;
  bool? complete;
  int? comments;
  int? kudos;
  final stats = work.querySelector('.stats');
  if (stats != null) {
    final languageElement = stats.querySelector('dd.language');
    if (languageElement != null) {
      language = languageElement.text;
    }
    final wordsElement = stats.querySelector('dd.words');
    if (wordsElement != null) {
      final wordsText = wordsElement.text.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(wordsText)) {
        words = int.parse(wordsText);
      }
    }
    final bookmarksElement = stats.querySelector('dd.bookmarks');
    if (bookmarksElement != null) {
      final bookmarksText = bookmarksElement.text.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(bookmarksText)) {
        bookmarks = int.parse(bookmarksText);
      }
    }
    final chaptersElement = stats.querySelector('dd.chapters');
    if (chaptersElement != null) {
      final chaptersText = chaptersElement.text.split('/')[0].replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(chaptersText)) {
        chapters = int.parse(chaptersText);
      }
    }
    final expectedChaptersElement = stats.querySelector('dd.chapters');
    if (expectedChaptersElement != null) {
      final expectedChaptersText = expectedChaptersElement.text.split('/').last.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(expectedChaptersText)) {
        expectedChapters = int.parse(expectedChaptersText);
      }
    }
    final hitsElement = stats.querySelector('dd.hits');
    if (hitsElement != null) {
      final hitsText = hitsElement.text.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(hitsText)) {
        hits = int.parse(hitsText);
      }
    }
    restricted = stats.querySelector('img[title="Restricted"]') != null;
    if (chapters != null && expectedChapters != null) {
      complete = chapters == expectedChapters;
    }
    final commentsElement = stats.querySelector('dd.comments');
    if (commentsElement != null) {
      final commentsText = commentsElement.text.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(commentsText)) {
        comments = int.parse(commentsText);
      }
    }
    final kudosElement = stats.querySelector('dd.kudos');
    if (kudosElement != null) {
      final kudosText = kudosElement.text.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(kudosText)) {
        kudos = int.parse(kudosText);
      }
    }

  }

  DateTime? workDate;
  DateFormat dateFormat = DateFormat("d MMM yyyy", "en_US");

  final dateElement = work.querySelector('p.datetime');
  if (dateElement != null) {
    workDate = dateFormat.parse(dateElement.text);
  }

  newWork.authors = authors;
  newWork.bookmarks = bookmarks ?? 0;
  newWork.categories = categories ?? [];
  newWork.nchapters = chapters ?? 1;
  newWork.characters = characters;
  newWork.complete = complete;
  if (workDate != null) {
    newWork.dateUpdated = workDate;
    newWork.datePublished = workDate;
  }
  newWork.expectedChapters = expectedChapters ?? chapters ?? 1;
  newWork.fandoms = fandoms;
  newWork.hits = hits ?? 0;
  newWork.comments = comments ?? 0;
  newWork.kudos = kudos ?? 0;
  newWork.language = language;
  newWork.rating = rating;
  newWork.relationships = relationships ;
  newWork.restricted = restricted;
  // newWork.series = series;
  newWork.summary = summary ?? '';
  newWork.tags = freeforms;
  newWork.title = workName;
  newWork.warnings = warnings;
  newWork.words = words ?? 0;
  return newWork;
}

String urlJoin(String base, [List<String>? args]) {
  String result = base;
  if (args != null) {
    for (final arg in args) {
      if (result.isNotEmpty && !result.endsWith('/')) {
        result += '/';
      }
      if (arg.isNotEmpty && !arg.startsWith('/')) {
        result += arg;
      } else {
        result += arg.substring(1);
      }
    }
  }
  return result;
}