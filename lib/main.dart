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

  // Visibilidad total: cualquier error asíncrono no capturado se imprime;
  // sin esto, un Future huérfano que revienta se pierde silenciosamente.
  FlutterError.onError = (details) {
    // ignore: avoid_print
    print('FLUTTER_ERROR: ${details.exception}\n${details.stack}');
  };
  PlatformDispatcher.instance.onError = (e, s) {
    // ignore: avoid_print
    print('PLATFORM_DISPATCHER_ERROR: $e\n$s');
    return true;
  };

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
