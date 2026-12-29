import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'data/database/app_database.dart';
import 'data/datasources/remote/ao3_remote_datasource.dart';
import 'presentation/providers/database_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  if (kDebugMode) {
    PlatformDispatcher.instance.onError = (e, s) {
      debugPrint('PLATFORM_DISPATCHER_ERROR: $e\n$s');
      return true;
    };
  }

  final database = AppDatabase();
  await database.initialize();

  final ao3DataSource = Ao3RemoteDataSource();
  await ao3DataSource.initialize();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        ao3RemoteDataSourceProvider.overrideWithValue(ao3DataSource),
      ],
      child: const FicShelfApp(),
    ),
  );
}
