import 'dart:async';

class Debouncer {
  final Duration delay;
  Timer? _timer;

  Debouncer({this.delay = const Duration(milliseconds: 300)});

  void call(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Cancela la acción pendiente sin esperar a que venza el retardo.
  ///
  /// Necesario al vaciar el campo de búsqueda: sin esto, la petición que se
  /// programó con el texto anterior se dispararía después de limpiarlo.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    cancel();
  }
}

class Throttler {
  final Duration interval;
  DateTime _lastCall = DateTime(0);

  Throttler({this.interval = const Duration(seconds: 1)});

  bool call() {
    final now = DateTime.now();
    if (now.difference(_lastCall) >= interval) {
      _lastCall = now;
      return true;
    }
    return false;
  }
}
