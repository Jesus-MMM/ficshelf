import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../data/repositories/auth_repository_impl.dart';
import 'database_provider.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final remote = ref.read(ao3RemoteDataSourceProvider);
  final secure = ref.read(secureStorageDataSourceProvider);
  return AuthRepositoryImpl(remoteDataSource: remote, secureStorage: secure);
});

final authStateProvider = StateNotifierProvider<AuthStateNotifier, AsyncValue<UserEntity?>>((ref) {
  return AuthStateNotifier(ref.read(authRepositoryProvider));
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authStateProvider).valueOrNull != null;
});

class AuthStateNotifier extends StateNotifier<AsyncValue<UserEntity?>> {
  final AuthRepository _authRepository;

  AuthStateNotifier(this._authRepository) : super(const AsyncValue.data(null));

  Future<void> login(String username, String password) async {
    state = const AsyncValue.loading();
    final result = await _authRepository.login(username, password);
    state = result.when(
      (user) => AsyncValue.data(user),
      (error) => AsyncValue.error(error, StackTrace.current),
    );
  }

  Future<void> logout() async {
    await _authRepository.logout();
    state = const AsyncValue.data(null);
  }

  /// Revalida la sesión guardada al arrancar la app.
  ///
  /// El usuario se escribe siempre, exista o no: sin esto, una sesión válida
  /// tras reiniciar dejaba el estado en `null` y la app arrancaba como invitado
  /// con la sesión ya iniciada en el datasource.
  Future<void> checkAuth() async {
    final result = await _authRepository.checkSavedCredentials();
    result.when(
      (user) => state = AsyncValue.data(user),
      (error) => state = const AsyncValue.data(null),
    );
  }
}
