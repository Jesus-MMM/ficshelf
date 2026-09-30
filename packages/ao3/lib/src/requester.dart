import 'dart:async';
import 'package:dio/dio.dart';
import 'session.dart';

var requester = Requester(-1, 60);

class Requester {
  int _rqtw = -1;
  int _timew = 60;
  final List<DateTime> _requests = <DateTime>[];
  int total = 0;
  GuestSession? session;
  final Dio dio = Dio();

  Requester(int rqtw, int timew, {this.session}) {
    _rqtw = rqtw;
    _timew = timew;
    // Sin esto, una conexión atascada cuelga la petición para siempre.
    dio.options.connectTimeout = const Duration(seconds: 10);
    dio.options.receiveTimeout = const Duration(seconds: 20);
  }

  Future<Response> request(String url, {Map<String, dynamic>? headers, bool followRedirects=true, GuestSession? session}) async {
    final opts = Options(headers: headers, followRedirects: followRedirects, validateStatus: (_) => true);
    if (_rqtw != -1) {
      if (_requests.length >= _rqtw) {
        while (_requests.isNotEmpty) {
          var t = DateTime.now();
          var dif = t.difference(_requests[0]).inSeconds;
          if (dif >= _timew) {
            _requests.removeAt(0);
          } else {
            break;
          }
        }
        if (_requests.length >= _rqtw) {
          var t = DateTime.now();
          var dif = t.difference(_requests[0]).inSeconds;
          await Future.delayed(Duration(seconds: _timew - dif));
          _requests.removeAt(0);
        }
      }
      if (_rqtw != -1) {
        _requests.add(DateTime.now());
      }
      total++;
    }
    var res = await (session?.get(url, headers: headers, followRedirects: followRedirects) ?? dio.get(url, options: opts));
    return res;
  }

  void setRqtw(int value) {
    _rqtw = value;
  }

  void setTimew(int value) {
    _timew = value;
  }
}