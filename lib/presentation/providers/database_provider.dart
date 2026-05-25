import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../../data/datasources/local/secure_storage_datasource.dart';
import '../../data/datasources/remote/ao3_remote_datasource.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Database must be initialized first via ProviderScope overrides');
});

final secureStorageDataSourceProvider = Provider<SecureStorageDataSource>((ref) {
  return SecureStorageDataSource(const FlutterSecureStorage());
});

final ao3RemoteDataSourceProvider = Provider<Ao3RemoteDataSource>((ref) {
  throw UnimplementedError('AO3 DataSource must be initialized first via ProviderScope overrides');
});
