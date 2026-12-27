import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:html/parser.dart' show parse;
import 'package:path/path.dart' as p;

import 'requester.dart';
import 'utils.dart';

final _fandomResources = {
 'anime_manga_fandoms': () => _downloadFandom('Anime%20*a*%20Manga', 'anime_manga_fandoms'),
 'books_literature_fandoms': () => _downloadFandom('Books%20*a*%20Literature', 'books_literature_fandoms'),
 'cartoons_comics_graphicnovels_fandoms': () => _downloadFandom('Cartoons%20*a*%20Comics%20*a*%20Graphic%20Novels', 'cartoons_comics_graphicnovels_fandoms'),
 'celebrities_real_people_fandoms': () => _downloadFandom('Celebrities%20*a*%20Real%20People', 'celebrities_real_people_fandoms'),
 'movies_fandoms': () => _downloadFandom('Movies', 'movies_fandoms'),
 'music_bands_fandoms': () => _downloadFandom('Music%20*a*%20Bands', 'music_bands_fandoms'),
 'other_media_fandoms': () => _downloadFandom('Other%20Media', 'other_media_fandoms'),
 'theater_fandoms': () => _downloadFandom('Theater', 'theater_fandoms'),
 'tvshows_fandoms': () => _downloadFandom('TV%20Shows', 'tvshows_fandoms'),
 'videogames_fandoms': () => _downloadFandom('Video%20Games', 'videogames_fandoms'),
 'uncategorized_fandoms': () => _downloadFandom('Uncategorized%20Fandoms', 'uncategorized_fandoms'),
};

final _languageResources = {
 'languages': _downloadLanguages,
};

final _resourceDicts = [
 ('fandoms', _fandomResources),
 ('languages', _languageResources),
];

Future<void> download(String resource) async {
 for (final (_, resourceDict) in _resourceDicts) {
   if (resourceDict.containsKey(resource)) {
     await resourceDict[resource]!();
     return;
   }
 }
 throw ArgumentError("'$resource' is not a valid resource");
}

Future<void> downloadAll({bool redownload = false}) async {
 final resources = getResources();
 for (final resourceType in resources.keys) {
   for (final resource in resources[resourceType]!) {
     if (redownload || !(await hasResource(resource))) {
       await download(resource);
     }
   }
 }
}


Future<void> downloadAllThreaded({bool redownload = false}) async {
 final threads = <Future<void>>[];
 final resources = getResources();
 for (final resourceType in resources.keys) {
   for (final resource in resources[resourceType]!) {
     if (redownload || !(await hasResource(resource))) {
       threads.add(download(resource));
     }
   }
 }
 await Future.wait(threads);
}

Map<String, List<String>> getResources() {
 final resources = <String, List<String>>{};
 for (final (resourceType, resourceDict) in _resourceDicts) {
   resources[resourceType] = resourceDict.keys.toList();
 }
 return resources;
}

Future<bool> hasResource(String resource) async {
 final path = p.dirname(p.fromUri(await Isolate.resolvePackageUri(Uri.parse('package:ao3_client/ao3.dart'))));
 final resourcesPath = p.join(path, 'resources');
 final files = await Directory(resourcesPath).list().toList();
 return files.any((file) => p.basename(file.path) == '$resource.pkl');
}


Future<void> _downloadFandom(String fandomKey, String name) async {
 final path = p.dirname(p.fromUri(await Isolate.resolvePackageUri(Uri.parse('package:ao3_client/ao3.dart'))));
 final fandoms = <String>[];

 try {
   final rsrcPath = p.join(path, 'resources');
   if (!await Directory(rsrcPath).exists()) {
     await Directory(rsrcPath).create();
   }
   final fandomPath = p.join(rsrcPath, 'fandoms');
   if (!await Directory(fandomPath).exists()) {
     await Directory(fandomPath).create();
   }

   final url = 'https://archiveofourown.org/media/$fandomKey/fandoms';
   print('Downloading from $url');
   final req = await requester.request(url);
   final soup = parse(req.data);
   final ol = soup.querySelector('ol.alphabet.fandom.index.group');
   if (ol != null) {
     for (final fandom in ol.querySelectorAll('a.tag')) {
       fandoms.add(fandom.text);
     }
   }

   final file = File(p.join(fandomPath, '$name.pkl'));
    await file.writeAsString(jsonEncode(fandoms));
 } on StateError catch (e) {
   throw UnexpectedResponseError("Couldn't download the desired resource. Do you have the latest version of ao3-api? ($e)");
 }

 print('Download complete (${fandoms.length} fandoms)');
}


Future<void> _downloadLanguages() async {
 final path = p.dirname(p.fromUri(await Isolate.resolvePackageUri(Uri.parse('package:ao3_client/ao3.dart'))));
  final List<Map<String, dynamic>> languages = [];

 try {
   final rsrcPath = p.join(path, 'resources');
   if (!await Directory(rsrcPath).exists()) {
     await Directory(rsrcPath).create();
   }
   final languagePath = p.join(rsrcPath, 'languages');
   if (!await Directory(languagePath).exists()) {
     await Directory(languagePath).create();
   }

   final url = 'https://archiveofourown.org/languages';
   print('Downloading from $url');
   final req = await requester.request(url);
   final soup = parse(req.data);
   final dl = soup.querySelector('dl.language.index.group');
   if (dl != null) {
     for (final dt in dl.querySelectorAll('dt')) {
       final a = dt.querySelector('a');
       final alias = a != null ? a.attributes['href']!.split('/').last : '';
      languages.add({"name": dt.text, "alias": alias});
     }
   }

   final file = File(p.join(languagePath, 'languages.pkl'));
   await file.writeAsString(jsonEncode(languages));
 } on StateError catch (e) {
   throw UnexpectedResponseError("Couldn't download the desired resource. Do you have the latest version of ao3-api? ($e)");
 }

 print('Download complete (${languages.length} languages)');
}