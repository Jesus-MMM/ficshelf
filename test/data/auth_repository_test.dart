import 'package:ficshelf/core/errors/exceptions.dart';
import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/data/datasources/local/secure_storage_datasource.dart';
import 'package:ficshelf/data/datasources/remote/ao3_remote_datasource.dart';
import 'package:ficshelf/data/repositories/auth_repository_impl.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Almacenamiento seguro en memoria: sustituye al plugin sin tocar canales.
class FakeSecureStorage extends SecureStorageDataSource {
  FakeSecureStorage() : super(const FlutterSecureStorage());

  final Map<String, String> values = {};

  @override
  Future<void> saveCredentials(String username, String password) async {
    values['ao3_username'] = username;
    values['ao3_password'] = password;
  }

  @override
  Future<Map<String, String?>> getCredentials() async => {
    'username': values['ao3_username'],
    'password': values['ao3_password'],
  };

  @override
  Future<void> clearCredentials() async => values.clear();

  @override
  Future<bool> hasCredentials() async =>
      (values['ao3_username']?.isNotEmpty ?? false);
}

/// Datasource de AO3 que responde lo que le pidan, sin red.
class FakeRemote extends Ao3RemoteDataSource {
  FakeRemote({this.authenticates = true, this.throwsOnLogin = false});

  /// Si el login "funciona".
  final bool authenticates;

  /// Si el login revienta como si fuera un fallo de red.
  final bool throwsOnLogin;

  final List<String> loginAttempts = [];
  bool loggedOut = false;

  @override
  Future<bool> login(String username, String password) async {
    loginAttempts.add(username);
    if (throwsOnLogin) {
      throw NetworkException('offline', code: 'NETWORK');
    }
    return authenticates;
  }

  @override
  Future<void> logout() async => loggedOut = true;

  @override
  bool get isAuthenticated => authenticates && !loggedOut;

  @override
  String? get currentUsername => isAuthenticated ? 'reader' : null;
}

void main() {
  late FakeSecureStorage storage;
  late FakeRemote remote;
  late AuthRepositoryImpl repository;

  setUp(() {
    storage = FakeSecureStorage();
    remote = FakeRemote();
    repository = AuthRepositoryImpl(
      remoteDataSource: remote,
      secureStorage: storage,
    );
  });

  group('AuthRepositoryImpl.login', () {
    test('returns the user and stores the credentials on success', () async {
      final result = await repository.login('reader', 'hunter2');

      final user = result.when((value) => value, (error) => fail('no user'));
      expect(user.username, 'reader');
      expect(storage.values['ao3_username'], 'reader');
      expect(storage.values['ao3_password'], 'hunter2');
    });

    test('fails without storing anything when the credentials are rejected',
        () async {
      remote = FakeRemote(authenticates: false);
      repository = AuthRepositoryImpl(
        remoteDataSource: remote,
        secureStorage: storage,
      );

      final result = await repository.login('reader', 'wrong');

      expect(result, isA<Failure<void>>());
      expect(storage.values, isEmpty);
    });
  });

  group('AuthRepositoryImpl.checkSavedCredentials', () {
    test('returns the user when the saved session is still valid', () async {
      await storage.saveCredentials('reader', 'hunter2');

      final result = await repository.checkSavedCredentials();

      final user = result.when((value) => value, (error) => null);
      expect(user?.username, 'reader');
      expect(remote.loginAttempts, ['reader']);
    });

    test('returns null when there is nothing saved', () async {
      final result = await repository.checkSavedCredentials();

      expect(result.when((value) => value, (error) => fail('should not fail')),
          isNull);
      expect(remote.loginAttempts, isEmpty);
    });

    test('returns null when only half of the credentials are saved', () async {
      storage.values['ao3_username'] = 'reader';

      final result = await repository.checkSavedCredentials();

      expect(result.when((value) => value, (error) => fail('should not fail')),
          isNull);
      expect(remote.loginAttempts, isEmpty);
    });

    test('returns null instead of failing when the login is rejected', () async {
      await storage.saveCredentials('reader', 'old-password');
      remote = FakeRemote(authenticates: false);
      repository = AuthRepositoryImpl(
        remoteDataSource: remote,
        secureStorage: storage,
      );

      final result = await repository.checkSavedCredentials();

      expect(result.when((value) => value, (error) => fail('should not fail')),
          isNull);
    });

    test('returns null instead of failing when the network is down', () async {
      await storage.saveCredentials('reader', 'hunter2');
      remote = FakeRemote(throwsOnLogin: true);
      repository = AuthRepositoryImpl(
        remoteDataSource: remote,
        secureStorage: storage,
      );

      final result = await repository.checkSavedCredentials();

      expect(result.when((value) => value, (error) => fail('should not fail')),
          isNull);
    });
  });

  group('AuthRepositoryImpl.logout', () {
    test('ends the session and forgets the credentials', () async {
      await storage.saveCredentials('reader', 'hunter2');

      final result = await repository.logout();

      expect(result is Success<void>, isTrue);
      expect(remote.loggedOut, isTrue);
      expect(storage.values, isEmpty);
    });
  });
}