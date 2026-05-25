import 'dart:developer' as dev;

class CloudflareBypass {
  static void log(String message) {
    dev.log('[CF] $message', name: 'ao3.debug');
  }
}
