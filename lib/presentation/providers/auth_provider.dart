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

final authStateProvider =
    StateNotifierProvider<AuthStateNotifier, AsyncValue<UserEntity?>>((ref) {
      return AuthStateNotifier(ref.read(authRepositoryProvider));
    });

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authStateProvider).valueOrNull != null;
});

class AuthStateNotifier extends StateNotifier<AsyncValue<UserEntity?>> {
  final AuthRepository _authRepository;
  Future<void>? _restoring;
  bool _manual = false;

  AuthStateNotifier(this._authRepository) : super(const AsyncValue.data(null));

  Future<void> login(String username, String password) async {
    _manual = true;
    state = const AsyncValue.loading();
    await _restoring;
    final result = await _authRepository.login(username, password);
    state = result.when(
      (user) => AsyncValue.data(user),
      (error) => AsyncValue.error(error, StackTrace.current),
    );
  }

  Future<void> logout() async {
    _manual = true;
    await _restoring;
    await _authRepository.logout();
    state = const AsyncValue.data(null);
  }

  // Manual login/logout takes precedence over a delayed startup response.
  Future<void> checkAuth() {
    if (_manual) return Future.value();
    return _restoring ??= _restore().whenComplete(() => _restoring = null);
  }

  Future<void> _restore() async {
    final result = await _authRepository.checkSavedCredentials();
    if (!mounted || _manual) return;
    result.when(
      (user) => state = AsyncValue.data(user),
      (error) => state = const AsyncValue.data(null),
    );
  }
}
