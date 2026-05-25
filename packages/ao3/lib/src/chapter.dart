import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:dio/dio.dart';

// import 'comment.dart';
import 'requester.dart';
import 'utils.dart';
import 'work.dart';

class Chapter {
  dynamic session;
  final Work _work;
  int? id;
  Document? _soup;
  String? _title;

  Chapter(this.id, this._work,
      {this.session, String? title, Document? soup, bool load = true}) {
    _title = title;
    _soup = soup;
    if (load) {
      reload();
    }
  }

  String? get authenticityToken => _work.authenticityToken;

  String get endNotes {
    String text = "";
    Element? notes = _soup?.querySelector("#chapter_${number}_endnotes");
    if (notes != null) {
      for (Element p in notes.querySelectorAll("p")) {
        text += "${p.text}\n";
      }
    }
    return text;
  }

  @override
  int get hashCode => id.hashCode;

  bool get loaded => _soup != null;

  int get number {
    if (this.id == null) {
      return 1;
    }
    final id = _soup!.querySelector("[id]");
    final idParts = id!.attributes["id"]!.split("-");
    return int.tryParse(idParts.last) ?? 1;
  }

  set soup(Document? soup) {
    _soup = soup;
  }

  String get startNotes {
    String text = "";
    Element? notes = _soup?.querySelector("#notes");
    if (notes != null) {
      for (Element p in notes.querySelectorAll("p")) {
        text += "${p.text.trim()}\n";
      }
    }
    return text;
  }

  String get summary {
    String text = "";
    Element? notes = _soup?.querySelector("#summary");
    if (notes != null) {
      for (Element p in notes.querySelectorAll("p")) {
        text += "${p.text.replaceAll("\n", "")}\n";
        if (p.nextElementSibling is Text) {
          text += p.nextElementSibling!.text;
        }
      }
    }
    return text;
  }

  String get text {
    String textContent = "";
    dynamic div;
    if (id != null) {
      div = _soup!.querySelector("div[role='article']")!;
    } else {
      div = _soup!;
    }

    div!.querySelectorAll("p, center").forEach((p) {
      textContent += "${p.text.replaceAll("\n", "")}\n";
      if (p.nextElementSibling is Text) {
        textContent += p.nextElementSibling!.text;
      }
    });

    return textContent;
  }

  String get title {
    if (id == null) {
      return _work.title;
    }
    if (_soup == null) {
      return _title!;
    }
    Element? prefaceGroup = _soup?.querySelector("div.chapter.preface.group");
    if (prefaceGroup == null) {
      return number.toString();
    }
    Element? title = prefaceGroup.querySelector("h3.title");
    if (title == null) {
      return number.toString();
    }
    return title.text;
  }

  

  String get url =>
      "https://archiveofourown.org/works/${_work.id}/chapters/$id";
  int get words => wordCount(text);

  Work get work => _work;

  @override
  bool operator ==(other) => other is Chapter && other.id == id;

  Future<Response> get(String url, {Map<String, String>? headers}) async {
    Requester requester = Requester(-1, 60);
    if (session == null) {
      return await requester.request(url, headers: headers);
    } else {
      return await requester.request(url, headers: headers, session: session);
    }
  }

  // Future<Response> comment(String commentText, {String email = "", String name = "", User? pseud}) async {
  //   if (id == null) {
  //     return await _work.comment(commentText, email, name, pseud);
  //   }

  //   if (!loaded) {
  //     throw UnloadedError("Chapter isn't loaded. Have you tried calling Chapter.reload()?");
  //   }

  //   if (session == null) {
  //     throw AuthError("Invalid session");
  //   }

  //   if (id != null) {
  //     return await comment(this, commentText, session, false, email: email, name: name, pseud: pseud);
  //   }

  //   throw Exception("Should not reach here");
  // }

  // List<Comment> getComments({int? maximum}) {
  //   if (id == null) {
  //     return _work.getComments(maximum: maximum);
  //   }

  //   if (!loaded) {
  //     throw UnloadedError("Chapter isn't loaded. Have you tried calling Chapter.reload()?");
  //   }

  //   String url = "https://archiveofourown.org/chapters/$id?page=%d&show_comments=true&view_adult=true";
  //   Document soup = request(url.replaceAll("%d", "1"));

  //   int pages = 0;
  //   Element? div = soup.querySelector("#comments_placeholder");
  //   Element? ol = div?.querySelector("ol.pagination.actions");
  //   if (ol == null) {
  //     pages = 1;
  //   } else {
  //     for (Element li in ol.querySelectorAll("li")) {
  //       if (int.tryParse(li.text) != null) {
  //         pages = int.parse(li.text);
  //         break;
  //       }
  //     }
  //   }

  //   List<Comment> comments = [];
  //   for (int page = 0; page < pages; page++) {
  //     if (page != 0) {
  //       soup = request(url.replaceAll("%d", "${page + 1}"));
  //     }
  //     ol = soup.querySelector("ol.thread");
  //     for (Element li in ol!.querySelectorAll("li[role='article']")) {
  //       if (maximum != null && comments.length >= maximum) {
  //         return comments;
  //       }
  //       int id = int.parse(li.attributes["id"]!.substring(8));

  //       Element? header = li.querySelector(".heading.byline");
  //       User? author = header?.querySelector("a") != null ? User(header!.querySelector("a")!.text, session, false) : null;

  //       String text = li.querySelector("blockquote") != null ? li.querySelector("blockquote")!.text : "";

  //       Comment comment = Comment(id, this, session: session, load: false);
  //       comment.authenticityToken = authenticityToken;
  //       comment.author = author;
  //       comment.text = text;
  //       comment._thread = null;
  //       comments.add(comment);
  //     }
  //   }
  //   return comments;
  // }

  List<(String, int)> getImages() {
    if (!loaded) {
      throw UnloadedError("Chapter isn't loaded");
    }

    List<(String, int)> images = [];
    int line = 0;
    Element? div = _soup?.querySelector("div.userstuff");
    for (Element p in div!.querySelectorAll("p")) {
      line++;
      for (Element img in p.querySelectorAll("img")) {
        if (img.attributes.containsKey("src")) {
          images.add((img.attributes["src"]!, line));
        }
      }
    }
    return images;
  }

  Future<void> reload() async {
    if (id == null) {
      return;
    }

    String url = "https://archiveofourown.org/works/${_work.id}/chapters/$id";
    _soup = await request(url);
  }

  Future<Document> request(String url) async {
    Response req = await get(url);
    return parse(req.data);
  }

  void setSession(dynamic session) {
    session = session;
  }

  @override
  String toString() {
    if (id == null) {
      return "Chapter [ONESHOT] from [$_work]";
    }
    try {
      return "<Chapter [$title ($number)] from [$_work]>";
    } catch (e) {
      return "<Chapter [$id] from [$_work]>";
    }
  }
}
