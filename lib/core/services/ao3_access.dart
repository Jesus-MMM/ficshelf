/// Only explicit challenges require user action. A timeout, rate limit or
/// server error must never send a reader to the browser.
enum Ao3Access { checking, available, unavailable, interaction }

Ao3Access classifyAccess({
  required int status,
  required String html,
  String? mitigation,
}) {
  final head = html.substring(0, html.length.clamp(0, 8192));
  if (mitigation == 'challenge' ||
      RegExp(
        r'<title[^>]*>\s*(Just a moment|Checking your browser|Attention Required!\s*\|\s*Cloudflare)',
        caseSensitive: false,
      ).hasMatch(head) ||
      head.contains('id="cf-browser-verification"')) {
    return Ao3Access.interaction;
  }
  if (status != 200 ||
      !RegExp(
        r'<title[^>]*>[^<]*Archive of Our Own',
        caseSensitive: false,
      ).hasMatch(head)) {
    return Ao3Access.unavailable;
  }
  return Ao3Access.available;
}

/// Only open the official origin, never a query string or arbitrary redirect.
String verificationPath(String? url) {
  final uri = Uri.tryParse(url ?? '');
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'archiveofourown.org') {
    return '/';
  }
  return RegExp(r'^/works/[0-9]+(?:/chapters/[0-9]+)?$').hasMatch(uri.path)
      ? uri.path
      : '/';
}
