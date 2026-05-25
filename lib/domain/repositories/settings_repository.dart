import '../../core/errors/result.dart';
import '../entities/settings_entity.dart';

abstract class SettingsRepository {
  Future<Result<SettingsEntity>> getSettings();
  Future<Result<void>> saveSettings(SettingsEntity settings);
  Future<Result<void>> resetSettings();
}
