import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/domain/entities/search_history_entity.dart';
import 'package:ficshelf/domain/entities/settings_entity.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:ficshelf/domain/repositories/search_repository.dart';
import 'package:ficshelf/domain/repositories/settings_repository.dart';
import 'package:ficshelf/presentation/providers/search_provider.dart';
import 'package:ficshelf/presentation/providers/settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Repositorio de búsqueda en memoria: guarda el historial y responde a las
/// búsquedas con una lista vacía, sin red ni base de datos.
class FakeSearchRepository implements SearchRepository {
  final Map<String, SearchHistoryEntity> _history = {};

  List<String> get savedQueries =>
      _history.values.map((entry) => entry.query).toList();

  List<SearchHistoryEntity> get history => _history.values
      .toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  @override
  Future<Result<List<WorkEntity>>> search(SearchFilters filters) async =>
      const Success(<WorkEntity>[]);

  @override
  Future<Result<Map<String, dynamic>>> searchWithTotal(
    SearchFilters filters,
  ) async =>
      const Success(<String, dynamic>{
        'results': <WorkEntity>[],
        'totalResults': 0,
      });

  @override
  Future<Result<List<SearchHistoryEntity>>> getSearchHistory() async =>
      Success(history);

  @override
  Future<Result<void>> saveSearchHistory(SearchHistoryEntity entry) async {
    _history[entry.id] = entry;
    return const Success(null);
  }

  @override
  Future<Result<void>> deleteSearchHistory(String id) async {
    _history.remove(id);
    return const Success(null);
  }

  @override
  Future<Result<void>> clearSearchHistory() async {
    _history.clear();
    return const Success(null);
  }

  @override
  Future<Result<List<String>>> autocompleteFandom(String query) async =>
      const Success(<String>[]);

  @override
  Future<Result<List<String>>> autocompleteTag(String query) async =>
      const Success(<String>[]);
}

/// Ajustes en memoria, para no tocar Hive en los tests.
class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository({this.saveSearchHistory = true});

  final bool saveSearchHistory;

  @override
  Future<Result<SettingsEntity>> getSettings() async => Success(
        SettingsEntity(saveSearchHistory: saveSearchHistory),
      );

  @override
  Future<Result<void>> saveSettings(SettingsEntity settings) async =>
      const Success(null);

  @override
  Future<Result<void>> resetSettings() async => const Success(null);
}

ProviderContainer containerWith({
  required FakeSearchRepository repository,
  bool saveSearchHistory = true,
}) {
  return ProviderContainer(
    overrides: [
      searchRepositoryProvider.overrideWithValue(repository),
      settingsProvider.overrideWith(
        (ref) => SettingsNotifier(
          FakeSettingsRepository(saveSearchHistory: saveSearchHistory),
        ),
      ),
    ],
  );
}

/// Carga los ajustes antes de buscar: con el provider frío, `valueOrNull` da
/// null y el notifier aplicaría el valor por defecto, no el del test.
Future<void> warmSettings(ProviderContainer container) async {
  for (var i = 0; i < 20; i++) {
    if (container.read(settingsProvider) is! AsyncLoading) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('settings never loaded');
}

void main() {
  group('SearchNotifier history', () {
    test('submit records the query, a plain search does not', () async {
      final repository = FakeSearchRepository();
      final container = containerWith(repository: repository);
      addTearDown(container.dispose);
      final notifier = container.read(searchProvider.notifier);
      await warmSettings(container);

      await notifier.search('star wars');
      expect(repository.savedQueries, isEmpty);

      await notifier.submit('star wars');
      expect(repository.savedQueries, ['star wars']);
    });

    test('debounced keystrokes never reach the history', () async {
      final repository = FakeSearchRepository();
      final container = containerWith(repository: repository);
      addTearDown(container.dispose);
      final notifier = container.read(searchProvider.notifier);
      await warmSettings(container);

      notifier.debouncedSearch('sta');
      notifier.debouncedSearch('star');
      notifier.debouncedSearch('star wars');
      // El debounce es de 400 ms: esperar más deja claro que ninguno graba.
      await Future<void>.delayed(const Duration(milliseconds: 550));

      expect(repository.savedQueries, isEmpty);
    });

    test('re-submitting a query replaces it instead of duplicating',
        () async {
      final repository = FakeSearchRepository();
      final container = containerWith(repository: repository);
      addTearDown(container.dispose);
      final notifier = container.read(searchProvider.notifier);
      await warmSettings(container);

      await notifier.submit('star wars');
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await notifier.submit('andor');
      await Future<void>.delayed(const Duration(milliseconds: 2));
      // Misma búsqueda con distinta caja/capitalización: una sola entrada.
      await notifier.submit('STAR WARS ');

      expect(repository.history, hasLength(2));
      expect(repository.history.first.query, 'STAR WARS');
      expect(repository.history.last.query, 'andor');
    });

    test('does not record anything when the setting is off', () async {
      final repository = FakeSearchRepository();
      final container = containerWith(
        repository: repository,
        saveSearchHistory: false,
      );
      addTearDown(container.dispose);
      final notifier = container.read(searchProvider.notifier);
      await warmSettings(container);

      await notifier.submit('star wars');

      expect(repository.savedQueries, isEmpty);
    });
  });
}
