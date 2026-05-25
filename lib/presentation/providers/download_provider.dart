import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/download_entity.dart';
import '../../domain/repositories/download_repository.dart';
import '../../data/repositories/download_repository_impl.dart';
import 'database_provider.dart';

final downloadRepositoryProvider = Provider<DownloadRepository>((ref) {
  final remote = ref.read(ao3RemoteDataSourceProvider);
  final db = ref.read(databaseProvider);
  return DownloadRepositoryImpl(remoteDataSource: remote, database: db);
});

final downloadsProvider = FutureProvider<List<DownloadEntity>>((ref) async {
  final repo = ref.read(downloadRepositoryProvider);
  final result = await repo.getDownloads();
  return result.when(
    (downloads) => downloads,
    (error) => throw error,
  );
});
