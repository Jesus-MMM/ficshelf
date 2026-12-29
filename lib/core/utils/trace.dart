import 'dart:io';
import 'package:flutter/foundation.dart' show kDebugMode;

/// Traza a fichero (cache de la app) + stdout. Necesario porque el stdout de
/// `flutter run` puede perder líneas largas (capítulo completo).
class Dbg {
  Dbg._();

  static File? _file;
  static bool _init = false;

  static void _ensure() {
    if (_init) return;
    _init = true;
    try {
      final dir = Directory.systemTemp; // cache dir de la app en Android
      _file = File('${dir.path}/trace.log');
      if (_file!.existsSync()) _file!.deleteSync();
    } catch (_) {
      _file = null;
    }
  }

  static void log(String msg) {
    if (!kDebugMode) return;
    final line = '[${DateTime.now().toIso8601String()}] $msg';
    try {
      _ensure();
      _file?.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {}
    // ignore: avoid_print
    print('TRACE $msg');
  }
}
