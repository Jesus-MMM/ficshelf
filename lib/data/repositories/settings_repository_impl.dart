import '../../core/errors/result.dart';
import '../../domain/entities/settings_entity.dart';
import '../../domain/repositories/settings_repository.dart';
import '../database/app_database.dart';
import '../models/settings_model.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final AppDatabase database;
  static const String _settingsKey = 'app_settings';

  SettingsRepositoryImpl({required this.database});

  @override
  Future<Result<SettingsEntity>> getSettings() async {
    try {
      final settings = database.settingsBox.get(_settingsKey);
      if (settings != null) {
        return Success(_mapToEntity(settings));
      }
      return Success(const SettingsEntity());
    } catch (e) {
      return Failure(AppFailure('Failed to get settings: $e'));
    }
  }

  @override
  Future<Result<void>> saveSettings(SettingsEntity settings) async {
    try {
      await database.settingsBox.put(_settingsKey, _mapToModel(settings));
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to save settings: $e'));
    }
  }

  @override
  Future<Result<void>> resetSettings() async {
    try {
      await database.settingsBox.delete(_settingsKey);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to reset settings: $e'));
    }
  }

  SettingsEntity _mapToEntity(AppSettings model) {
    return SettingsEntity(
      themeMode: model.themeMode,
      useAmoledDark: model.useAmoledDark,
      useSepiaMode: model.useSepiaMode,
      useSystemTheme: model.useSystemTheme,
      readerFontSize: model.readerFontSize,
      readerLineHeight: model.readerLineHeight,
      readerMargin: model.readerMargin,
      readerFontFamily: model.readerFontFamily,
      readerTapToScroll: model.readerTapToScroll,
      readerShowTimeRemaining: model.readerShowTimeRemaining,
      prefetchCount: model.prefetchCount,
      continuousReading: model.continuousReading,
      readerAutoScroll: model.readerAutoScroll,
      readerAutoScrollSpeed: model.readerAutoScrollSpeed,
      readerFullScreen: model.readerFullScreen,
      readerKeepScreenOn: model.readerKeepScreenOn,
      cacheSizeLimit: model.cacheSizeLimit,
      autoDownload: model.autoDownload,
      wifiOnlyDownload: model.wifiOnlyDownload,
      maxDownloadChapters: model.maxDownloadChapters,
      downloadIncludeImages: model.downloadIncludeImages,
      ttsEnabled: model.ttsEnabled,
      ttsSpeed: model.ttsSpeed,
      ttsPitch: model.ttsPitch,
      translationAutoTranslate: model.translationAutoTranslate,
      translationProvider: model.translationProvider,
      translationSourceLanguage: model.translationSourceLanguage,
      translationTargetLanguage: model.translationTargetLanguage,
      translationLibreEndpoint: model.translationLibreEndpoint,
      translationDeeplFreeTier: model.translationDeeplFreeTier,
      notificationsEnabled: model.notificationsEnabled,
      notifyBookmarks: model.notifyBookmarks,
      notifySubscriptions: model.notifySubscriptions,
      analyticsEnabled: model.analyticsEnabled,
      saveSearchHistory: model.saveSearchHistory,
      smartRecommendations: model.smartRecommendations,
    );
  }

  AppSettings _mapToModel(SettingsEntity entity) {
    return AppSettings(
      themeMode: entity.themeMode,
      useAmoledDark: entity.useAmoledDark,
      useSepiaMode: entity.useSepiaMode,
      useSystemTheme: entity.useSystemTheme,
      readerFontSize: entity.readerFontSize,
      readerLineHeight: entity.readerLineHeight,
      readerMargin: entity.readerMargin,
      readerFontFamily: entity.readerFontFamily,
      readerTapToScroll: entity.readerTapToScroll,
      readerShowTimeRemaining: entity.readerShowTimeRemaining,
      prefetchCount: entity.prefetchCount,
      continuousReading: entity.continuousReading,
      readerAutoScroll: entity.readerAutoScroll,
      readerAutoScrollSpeed: entity.readerAutoScrollSpeed,
      readerFullScreen: entity.readerFullScreen,
      readerKeepScreenOn: entity.readerKeepScreenOn,
      cacheSizeLimit: entity.cacheSizeLimit,
      autoDownload: entity.autoDownload,
      wifiOnlyDownload: entity.wifiOnlyDownload,
      maxDownloadChapters: entity.maxDownloadChapters,
      downloadIncludeImages: entity.downloadIncludeImages,
      ttsEnabled: entity.ttsEnabled,
      ttsSpeed: entity.ttsSpeed,
      ttsPitch: entity.ttsPitch,
      translationAutoTranslate: entity.translationAutoTranslate,
      translationProvider: entity.translationProvider,
      translationSourceLanguage: entity.translationSourceLanguage,
      translationTargetLanguage: entity.translationTargetLanguage,
      translationLibreEndpoint: entity.translationLibreEndpoint,
      translationDeeplFreeTier: entity.translationDeeplFreeTier,
      notificationsEnabled: entity.notificationsEnabled,
      notifyBookmarks: entity.notifyBookmarks,
      notifySubscriptions: entity.notifySubscriptions,
      analyticsEnabled: entity.analyticsEnabled,
      saveSearchHistory: entity.saveSearchHistory,
      smartRecommendations: entity.smartRecommendations,
    );
  }
}
