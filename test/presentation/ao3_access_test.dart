import 'package:ficshelf/core/services/ao3_access.dart';
import 'package:ficshelf/data/repositories/auth_repository_impl.dart';
import 'package:ficshelf/presentation/providers/auth_provider.dart';
import 'package:ficshelf/presentation/providers/webview_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import '../data/auth_repository_test.dart' show FakeRemote, FakeSecureStorage;

void main() {
  test('Normal AO3 page needs no particular cookie count', () {
    expect(
      classifyAccess(
        status: 200,
        html: '<title>Home | Archive of Our Own</title>',
      ),
      Ao3Access.available,
    );
  });

  test('Only explicit verification responses ask for interaction', () {
    for (final status in [403, 429, 503]) {
      expect(classifyAccess(status: status, html: ''), Ao3Access.unavailable);
    }
    expect(
      classifyAccess(status: 403, html: '', mitigation: 'challenge'),
      Ao3Access.interaction,
    );
    expect(
      classifyAccess(status: 200, html: '<title>Just a moment...</title>'),
      Ao3Access.interaction,
    );
  });

  test('Manual access retains only the official work or chapter path', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(accessProvider.notifier)
        .requireInteraction(
          'https://archiveofourown.org/works/12/chapters/15?q=private',
        );
    expect(container.read(accessProvider).path, '/works/12/chapters/15');
    expect(container.read(accessProvider).status, Ao3Access.interaction);
    expect(verificationPath('https://example.org/works/12'), '/');
    expect(verificationPath('https://archiveofourown.org/users/login'), '/');
  });

  test(
    'Concurrent restoration runs once and logout takes precedence',
    () async {
      final remote = FakeRemote();
      final secure = FakeSecureStorage();
      await secure.saveCredentials('reader', 'test');
      final auth = AuthStateNotifier(
        AuthRepositoryImpl(remoteDataSource: remote, secureStorage: secure),
      );
      addTearDown(auth.dispose);
      await Future.wait([auth.checkAuth(), auth.checkAuth(), auth.logout()]);
      await auth.checkAuth();
      expect(remote.loginAttempts, ['reader']);
      expect(remote.loggedOut, isTrue);
      expect(secure.values, isEmpty);
    },
  );
}
