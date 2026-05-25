import '../../core/errors/result.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<Result<UserEntity>> login(String username, String password);
  Future<Result<void>> logout();
  Future<Result<bool>> isAuthenticated();
  Future<Result<UserEntity?>> getCurrentUser();
  Future<Result<bool>> checkSavedCredentials();
  Future<Result<void>> saveCredentials(String username, String password);
  Future<Result<void>> clearCredentials();
}
