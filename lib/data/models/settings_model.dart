import 'package:flutter/material.dart';

import '../../domain/entities/translation_entity.dart';

class AppSettings {
  final ThemeMode themeMode;
  final bool useAmoledDark;
  final bool useSepiaMode;
  final bool useSystemTheme;

  final double readerFontSize;
  final double readerLineHeight;
  final double readerMargin;
  final String? readerFontFamily;
  final bool readerTapToScroll;
  final bool readerShowTimeRemaining;
  final int prefetchCount;
  final bool continuousReading;
  final bool readerAutoScroll;
  final double readerAutoScrollSpeed;
  final bool readerFullScreen;
  final bool readerKeepScreenOn;

  final int cacheSizeLimit;
  final bool autoDownload;
  final bool wifiOnlyDownload;
  final int maxDownloadChapters;
  final bool downloadIncludeImages;

  final bool ttsEnabled;
  final double ttsSpeed;
  final double ttsPitch;

  final bool translationAutoTranslate;
  final TranslationProvider translationProvider;
  final String translationSourceLanguage;
  final String translationTargetLanguage;
  final String translationLibreEndpoint;
  final bool translationDeeplFreeTier;

  final bool notificationsEnabled;
  final bool notifyBookmarks;
  final bool notifySubscriptions;

  final bool analyticsEnabled;
  final bool saveSearchHistory;
  final bool smartRecommendations;

  AppSettings({
    this.themeMode = ThemeMode.dark,
    this.useAmoledDark = false,
    this.useSepiaMode = false,
    this.useSystemTheme = false,
    this.readerFontSize = 16,
    this.readerLineHeight = 1.6,
    this.readerMargin = 16,
    this.readerFontFamily,
    this.readerTapToScroll = true,
    this.readerShowTimeRemaining = true,
    this.prefetchCount = 1,
    this.continuousReading = false,
    this.readerAutoScroll = false,
    this.readerAutoScrollSpeed = 0.5,
    this.readerFullScreen = false,
    this.readerKeepScreenOn = true,
    this.cacheSizeLimit = 500,
    this.autoDownload = false,
    this.wifiOnlyDownload = true,
    this.maxDownloadChapters = 50,
    this.downloadIncludeImages = true,
    this.ttsEnabled = false,
    this.ttsSpeed = 1.0,
    this.ttsPitch = 1.0,
    this.translationAutoTranslate = false,
    this.translationProvider = TranslationProvider.google,
    this.translationSourceLanguage = kAutoLanguage,
    this.translationTargetLanguage = TranslationConfig.defaultTargetLanguage,
    this.translationLibreEndpoint = TranslationConfig.defaultLibreEndpoint,
    this.translationDeeplFreeTier = true,
    this.notificationsEnabled = true,
    this.notifyBookmarks = true,
    this.notifySubscriptions = true,
    this.analyticsEnabled = true,
    this.saveSearchHistory = true,
    this.smartRecommendations = true,
  });

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'useAmoledDark': useAmoledDark,
    'useSepiaMode': useSepiaMode,
    'useSystemTheme': useSystemTheme,
    'readerFontSize': readerFontSize,
    'readerLineHeight': readerLineHeight,
    'readerMargin': readerMargin,
    'readerFontFamily': readerFontFamily,
    'readerTapToScroll': readerTapToScroll,
    'readerShowTimeRemaining': readerShowTimeRemaining,
    'prefetchCount': prefetchCount,
    'continuousReading': continuousReading,
    'readerAutoScroll': readerAutoScroll,
    'readerAutoScrollSpeed': readerAutoScrollSpeed,
    'readerFullScreen': readerFullScreen,
    'readerKeepScreenOn': readerKeepScreenOn,
    'cacheSizeLimit': cacheSizeLimit,
    'autoDownload': autoDownload,
    'wifiOnlyDownload': wifiOnlyDownload,
    'maxDownloadChapters': maxDownloadChapters,
    'downloadIncludeImages': downloadIncludeImages,
    'ttsEnabled': ttsEnabled,
    'ttsSpeed': ttsSpeed,
    'ttsPitch': ttsPitch,
    'translationAutoTranslate': translationAutoTranslate,
    'translationProvider': translationProvider.name,
    'translationSourceLanguage': translationSourceLanguage,
    'translationTargetLanguage': translationTargetLanguage,
    'translationLibreEndpoint': translationLibreEndpoint,
    'translationDeeplFreeTier': translationDeeplFreeTier,
    'notificationsEnabled': notificationsEnabled,
    'notifyBookmarks': notifyBookmarks,
    'notifySubscriptions': notifySubscriptions,
    'analyticsEnabled': analyticsEnabled,
    'saveSearchHistory': saveSearchHistory,
    'smartRecommendations': smartRecommendations,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values.firstWhere(
      (e) => e.name == json['themeMode'],
      orElse: () => ThemeMode.dark,
    ),
    useAmoledDark: json['useAmoledDark'] as bool? ?? false,
    useSepiaMode: json['useSepiaMode'] as bool? ?? false,
    useSystemTheme: json['useSystemTheme'] as bool? ?? false,
    readerFontSize: (json['readerFontSize'] as num?)?.toDouble() ?? 16,
    readerLineHeight: (json['readerLineHeight'] as num?)?.toDouble() ?? 1.6,
    readerMargin: (json['readerMargin'] as num?)?.toDouble() ?? 16,
    readerFontFamily: json['readerFontFamily'] as String?,
    readerTapToScroll: json['readerTapToScroll'] as bool? ?? true,
    readerShowTimeRemaining: json['readerShowTimeRemaining'] as bool? ?? true,
    prefetchCount: json['prefetchCount'] as int? ?? 1,
    continuousReading: json['continuousReading'] as bool? ?? false,
    readerAutoScroll: json['readerAutoScroll'] as bool? ?? false,
    readerAutoScrollSpeed:
        (json['readerAutoScrollSpeed'] as num?)?.toDouble() ?? 0.5,
    readerFullScreen: json['readerFullScreen'] as bool? ?? false,
    readerKeepScreenOn: json['readerKeepScreenOn'] as bool? ?? true,
    cacheSizeLimit: json['cacheSizeLimit'] as int? ?? 500,
    autoDownload: json['autoDownload'] as bool? ?? false,
    wifiOnlyDownload: json['wifiOnlyDownload'] as bool? ?? true,
    maxDownloadChapters: json['maxDownloadChapters'] as int? ?? 50,
    downloadIncludeImages: json['downloadIncludeImages'] as bool? ?? true,
    ttsEnabled: json['ttsEnabled'] as bool? ?? false,
    ttsSpeed: (json['ttsSpeed'] as num?)?.toDouble() ?? 1.0,
    ttsPitch: (json['ttsPitch'] as num?)?.toDouble() ?? 1.0,
    // `TranslationProvider.parse` cae en Google si el nombre guardado no
    // existe: los proveedores se añaden con el tiempo y una instalación
    // vieja nunca debe quedarse sin traducir por ello.
    translationAutoTranslate:
        json['translationAutoTranslate'] as bool? ?? false,
    translationProvider: TranslationProvider.parse(
      json['translationProvider'] as String?,
    ),
    translationSourceLanguage:
        json['translationSourceLanguage'] as String? ?? kAutoLanguage,
    translationTargetLanguage:
        json['translationTargetLanguage'] as String? ??
        TranslationConfig.defaultTargetLanguage,
    translationLibreEndpoint:
        json['translationLibreEndpoint'] as String? ??
        TranslationConfig.defaultLibreEndpoint,
    translationDeeplFreeTier: json['translationDeeplFreeTier'] as bool? ?? true,
    notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
    notifyBookmarks: json['notifyBookmarks'] as bool? ?? true,
    notifySubscriptions: json['notifySubscriptions'] as bool? ?? true,
    analyticsEnabled: json['analyticsEnabled'] as bool? ?? true,
    saveSearchHistory: json['saveSearchHistory'] as bool? ?? true,
    smartRecommendations: json['smartRecommendations'] as bool? ?? true,
  );

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? useAmoledDark,
    bool? useSepiaMode,
    bool? useSystemTheme,
    double? readerFontSize,
    double? readerLineHeight,
    double? readerMargin,
    String? readerFontFamily,
    bool? readerTapToScroll,
    bool? readerShowTimeRemaining,
    int? prefetchCount,
    bool? continuousReading,
    bool? readerAutoScroll,
    double? readerAutoScrollSpeed,
    bool? readerFullScreen,
    bool? readerKeepScreenOn,
    int? cacheSizeLimit,
    bool? autoDownload,
    bool? wifiOnlyDownload,
    int? maxDownloadChapters,
    bool? downloadIncludeImages,
    bool? ttsEnabled,
    double? ttsSpeed,
    double? ttsPitch,
    bool? translationAutoTranslate,
    TranslationProvider? translationProvider,
    String? translationSourceLanguage,
    String? translationTargetLanguage,
    String? translationLibreEndpoint,
    bool? translationDeeplFreeTier,
    bool? notificationsEnabled,
    bool? notifyBookmarks,
    bool? notifySubscriptions,
    bool? analyticsEnabled,
    bool? saveSearchHistory,
    bool? smartRecommendations,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    useAmoledDark: useAmoledDark ?? this.useAmoledDark,
    useSepiaMode: useSepiaMode ?? this.useSepiaMode,
    useSystemTheme: useSystemTheme ?? this.useSystemTheme,
    readerFontSize: readerFontSize ?? this.readerFontSize,
    readerLineHeight: readerLineHeight ?? this.readerLineHeight,
    readerMargin: readerMargin ?? this.readerMargin,
    readerFontFamily: readerFontFamily ?? this.readerFontFamily,
    readerTapToScroll: readerTapToScroll ?? this.readerTapToScroll,
    readerShowTimeRemaining:
        readerShowTimeRemaining ?? this.readerShowTimeRemaining,
    prefetchCount: prefetchCount ?? this.prefetchCount,
    continuousReading: continuousReading ?? this.continuousReading,
    readerAutoScroll: readerAutoScroll ?? this.readerAutoScroll,
    readerAutoScrollSpeed: readerAutoScrollSpeed ?? this.readerAutoScrollSpeed,
    readerFullScreen: readerFullScreen ?? this.readerFullScreen,
    readerKeepScreenOn: readerKeepScreenOn ?? this.readerKeepScreenOn,
    cacheSizeLimit: cacheSizeLimit ?? this.cacheSizeLimit,
    autoDownload: autoDownload ?? this.autoDownload,
    wifiOnlyDownload: wifiOnlyDownload ?? this.wifiOnlyDownload,
    maxDownloadChapters: maxDownloadChapters ?? this.maxDownloadChapters,
    downloadIncludeImages: downloadIncludeImages ?? this.downloadIncludeImages,
    ttsEnabled: ttsEnabled ?? this.ttsEnabled,
    ttsSpeed: ttsSpeed ?? this.ttsSpeed,
    ttsPitch: ttsPitch ?? this.ttsPitch,
    translationAutoTranslate:
        translationAutoTranslate ?? this.translationAutoTranslate,
    translationProvider: translationProvider ?? this.translationProvider,
    translationSourceLanguage:
        translationSourceLanguage ?? this.translationSourceLanguage,
    translationTargetLanguage:
        translationTargetLanguage ?? this.translationTargetLanguage,
    translationLibreEndpoint:
        translationLibreEndpoint ?? this.translationLibreEndpoint,
    translationDeeplFreeTier:
        translationDeeplFreeTier ?? this.translationDeeplFreeTier,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    notifyBookmarks: notifyBookmarks ?? this.notifyBookmarks,
    notifySubscriptions: notifySubscriptions ?? this.notifySubscriptions,
    analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
    saveSearchHistory: saveSearchHistory ?? this.saveSearchHistory,
    smartRecommendations: smartRecommendations ?? this.smartRecommendations,
  );
}
