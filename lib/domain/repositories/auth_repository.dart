import '../../core/errors/result.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<Result<UserEntity>> login(String username, String password);
  Future<Result<void>> logout();
  Future<Result<bool>> isAuthenticated();
  Future<Result<UserEntity?>> getCurrentUser();

  /// Revalida las credenciales guardadas al arrancar.
  ///
  /// Devuelve el usuario si la sesión sigue viva, o `null` si no hay
  /// credenciales o ya no valen. Nunca falla por credenciales caducadas: eso es
  /// el estado normal de "hay que volver a entrar", no un error de la app.
  Future<Result<UserEntity?>> checkSavedCredentials();
  Future<Result<void>> saveCredentials(String username, String password);
  Future<Result<void>> clearCredentials();
}
