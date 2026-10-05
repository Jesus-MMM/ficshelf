import '../../core/errors/result.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/remote/ao3_remote_datasource.dart';
import '../datasources/local/secure_storage_datasource.dart';
import '../../core/errors/exceptions.dart';

class AuthRepositoryImpl implements AuthRepository {
  final Ao3RemoteDataSource remoteDataSource;
  final SecureStorageDataSource secureStorage;

  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.secureStorage,
  });

  @override
  Future<Result<UserEntity>> login(String username, String password) async {
    try {
      final success = await remoteDataSource.login(username, password);
      if (success) {
        await secureStorage.saveCredentials(username, password);
        return Success(UserEntity(username: username));
      }
      return Failure(AppFailure('Login failed', code: 'LOGIN_FAILED'));
    } on AuthException catch (e) {
      return Failure(AppFailure(e.message, code: e.code));
    } on NetworkException catch (e) {
      return Failure(AppFailure(e.message, code: e.code));
    } catch (e) {
      return Failure(AppFailure('Unexpected error: $e', code: 'UNEXPECTED'));
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      await remoteDataSource.logout();
      await secureStorage.clearCredentials();
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to logout: $e'));
    }
  }

  @override
  Future<Result<bool>> isAuthenticated() async {
    try {
      return Success(remoteDataSource.isAuthenticated);
    } catch (e) {
      return Failure(AppFailure('Failed to check auth status'));
    }
  }

  @override
  Future<Result<UserEntity?>> getCurrentUser() async {
    try {
      if (remoteDataSource.isAuthenticated &&
          remoteDataSource.currentUsername != null) {
        return Success(UserEntity(username: remoteDataSource.currentUsername!));
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to get current user'));
    }
  }

  @override
  Future<Result<UserEntity?>> checkSavedCredentials() async {
    try {
      final hasCreds = await secureStorage.hasCredentials();
      if (!hasCreds) return const Success(null);

      final creds = await secureStorage.getCredentials();
      final username = creds['username'];
      final password = creds['password'];
      if (username == null || password == null) return const Success(null);

      // Reutiliza login(), que además refresca las credenciales guardadas: el
      // mismo camino sirve para el primer login y para el de arranque.
      final result = await login(username, password);
      final user = result.when(
        (user) => user,
        // Un fallo al revalidar la sesión no es un error de la app: se
        // devuelve "no autenticado" y el usuario puede volver a entrar.
        (error) => null,
      );
      return Success(user);
    } catch (e) {
      return const Success(null);
    }
  }

  @override
  Future<Result<void>> saveCredentials(String username, String password) async {
    try {
      await secureStorage.saveCredentials(username, password);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to save credentials'));
    }
  }

  @override
  Future<Result<void>> clearCredentials() async {
    try {
      await secureStorage.clearCredentials();
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to clear credentials'));
    }
  }
}
