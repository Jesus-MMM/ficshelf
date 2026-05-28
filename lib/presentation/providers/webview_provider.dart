import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/webview_service.dart';

final webViewServiceProvider = Provider<WebViewService>((ref) {
  return WebViewService();
});
