import 'package:ao3_client/ao3.dart' as ao3;
import 'package:ficshelf/core/errors/exceptions.dart';
import 'package:ficshelf/data/datasources/remote/ao3_remote_datasource.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sesión autenticada falsa: graba el estado que heredó de la sesión invitada
/// y decide si el login falla, sin tocar la red.
class RecordingSession extends ao3.Session {
  RecordingSession(super.username, super.password);

  bool authenticateCalled = false;
  String? inheritedUserAgent;
  bool inheritedCfClearance = false;
  bool rejectCredentials = false;

  @override
  Future<void> authenticate() async {
    authenticateCalled = true;
    inheritedUserAgent = userAgent;
    final cookies = await cookieJar.loadForRequest(
      Uri.parse('https://archiveofourown.org/'),
    );
    inheritedCfClearance =
        cookies.any((cookie) => cookie.name == 'cf_clearance');
    if (rejectCredentials) {
      throw ao3.LoginError('AO3 rejected the credentials for this login.');
    }
    isAuthed = true;
  }
}

final _ao3Uri = Uri.parse('https://archiveofourown.org/');

Future<CookieJar> jarWithCookies() async {
  final jar = CookieJar();
  await jar.saveFromResponse(_ao3Uri, [
    Cookie('cf_clearance', 'challenge-passed')..domain = '.archiveofourown.org',
    Cookie('view_adult', 'yes')..domain = '.archiveofourown.org',
  ]);
  return jar;
}

void main() {
  group('Ao3RemoteDataSource.adoptSessionState', () {
    test('copies the User-Agent and the Cloudflare cookies', () async {
      final from = ao3.GuestSession();
      await from.setUserAgent('WebViewUA/1.0');
      from.cookieJar = await jarWithCookies();
      final to = ao3.Session('reader', 'hunter2');

      await Ao3RemoteDataSource.adoptSessionState(from: from, to: to);

      expect(to.userAgent, 'WebViewUA/1.0');
      final cookies = await to.cookieJar.loadForRequest(_ao3Uri);
      expect(cookies.map((c) => c.name), containsAll(['cf_clearance', 'view_adult']));
    });

    test('tolerates a null source session', () async {
      final to = ao3.Session('reader', 'hunter2');
      final before = to.userAgent;

      await Ao3RemoteDataSource.adoptSessionState(from: null, to: to);

      // Sin sesión de origen no hay nada que heredar: la sesión
      // conserva el User-Agent que trae de fábrica.
      expect(to.userAgent, before);
    });
  });

  group('Ao3RemoteDataSource.login', () {
    late Ao3RemoteDataSource dataSource;
    late RecordingSession authSession;

    setUp(() async {
      dataSource = Ao3RemoteDataSource();
      await dataSource.initialize();
      // El gate ya habría pasado el reto: la sesión invitada lleva cookies.
      await dataSource.setUserAgent('WebViewUA/1.0');
      dataSource.session!.cookieJar = await jarWithCookies();

      authSession = RecordingSession('reader', 'hunter2');
      dataSource.createAuthSession = (_, _) => authSession;
    });

    test('inherits the Cloudflare session and reports success', () async {
      final result = await dataSource.login('reader', 'hunter2');

      expect(result, isTrue);
      expect(authSession.authenticateCalled, isTrue);
      expect(authSession.inheritedUserAgent, 'WebViewUA/1.0');
      expect(authSession.inheritedCfClearance, isTrue);
      expect(dataSource.isAuthenticated, isTrue);
      expect(dataSource.currentUsername, 'reader');
    });

    test('maps a credential rejection to AuthException', () async {
      authSession.rejectCredentials = true;

      await expectLater(
        dataSource.login('reader', 'wrong'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.code, 'code', 'LOGIN_FAILED')
              .having((e) => e.message, 'message', contains('rejected')),
        ),
      );
    });
  });

  group('Ao3RemoteDataSource.logout', () {
    test('keeps the guest session with its Cloudflare cookies', () async {
      final dataSource = Ao3RemoteDataSource();
      await dataSource.initialize();
      final guest = dataSource.session!;
      guest.cookieJar = await jarWithCookies();

      await dataSource.logout();

      expect(dataSource.isAuthenticated, isFalse);
      // Sin la jarra intacta, el siguiente login volvería a comerse el reto.
      final cookies = await dataSource.session!.cookieJar.loadForRequest(_ao3Uri);
      expect(cookies.map((c) => c.name), contains('cf_clearance'));
      expect(identical(dataSource.session, guest), isTrue);
    });
  });
}
