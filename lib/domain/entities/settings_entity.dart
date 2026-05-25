import 'package:flutter/material.dart';

class SettingsEntity {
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

  final bool notificationsEnabled;
  final bool notifyBookmarks;
  final bool notifySubscriptions;

  final bool analyticsEnabled;
  final bool saveSearchHistory;
  final bool smartRecommendations;

  const SettingsEntity({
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
    this.notificationsEnabled = true,
    this.notifyBookmarks = true,
    this.notifySubscriptions = true,
    this.analyticsEnabled = true,
    this.saveSearchHistory = true,
    this.smartRecommendations = true,
  });

  SettingsEntity copyWith({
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
    bool? notificationsEnabled,
    bool? notifyBookmarks,
    bool? notifySubscriptions,
    bool? analyticsEnabled,
    bool? saveSearchHistory,
    bool? smartRecommendations,
  }) =>
      SettingsEntity(
        themeMode: themeMode ?? this.themeMode,
        useAmoledDark: useAmoledDark ?? this.useAmoledDark,
        useSepiaMode: useSepiaMode ?? this.useSepiaMode,
        useSystemTheme: useSystemTheme ?? this.useSystemTheme,
        readerFontSize: readerFontSize ?? this.readerFontSize,
        readerLineHeight: readerLineHeight ?? this.readerLineHeight,
        readerMargin: readerMargin ?? this.readerMargin,
        readerFontFamily: readerFontFamily ?? this.readerFontFamily,
        readerTapToScroll: readerTapToScroll ?? this.readerTapToScroll,
        readerShowTimeRemaining: readerShowTimeRemaining ?? this.readerShowTimeRemaining,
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
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        notifyBookmarks: notifyBookmarks ?? this.notifyBookmarks,
        notifySubscriptions: notifySubscriptions ?? this.notifySubscriptions,
        analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
        saveSearchHistory: saveSearchHistory ?? this.saveSearchHistory,
        smartRecommendations: smartRecommendations ?? this.smartRecommendations,
      );
}
