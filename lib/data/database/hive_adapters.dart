import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import '../models/work_model.dart';
import '../models/chapter_model.dart';
import '../models/user_model.dart';
import '../models/reading_history_model.dart';
import '../models/search_history_model.dart';
import '../models/bookmark_model.dart';
import '../models/download_model.dart';
import '../models/library_item.dart';
import '../models/settings_model.dart';

class WorkModelAdapter extends TypeAdapter<WorkModel> {
  @override
  final int typeId = 0;

  @override
  WorkModel read(BinaryReader reader) {
    final data = reader.read();
    return WorkModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, WorkModel obj) {
    writer.write(obj.toJson());
  }
}

class ChapterModelAdapter extends TypeAdapter<ChapterModel> {
  @override
  final int typeId = 1;

  @override
  ChapterModel read(BinaryReader reader) {
    final data = reader.read();
    return ChapterModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, ChapterModel obj) {
    writer.write(obj.toJson());
  }
}

class UserModelAdapter extends TypeAdapter<UserModel> {
  @override
  final int typeId = 2;

  @override
  UserModel read(BinaryReader reader) {
    final data = reader.read();
    return UserModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, UserModel obj) {
    writer.write(obj.toJson());
  }
}

class ReadingHistoryModelAdapter extends TypeAdapter<ReadingHistoryModel> {
  @override
  final int typeId = 3;

  @override
  ReadingHistoryModel read(BinaryReader reader) {
    final data = reader.read();
    return ReadingHistoryModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, ReadingHistoryModel obj) {
    writer.write(obj.toJson());
  }
}

class SearchHistoryModelAdapter extends TypeAdapter<SearchHistoryModel> {
  @override
  final int typeId = 4;

  @override
  SearchHistoryModel read(BinaryReader reader) {
    final data = reader.read();
    return SearchHistoryModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, SearchHistoryModel obj) {
    writer.write(obj.toJson());
  }
}

class BookmarkModelAdapter extends TypeAdapter<BookmarkModel> {
  @override
  final int typeId = 5;

  @override
  BookmarkModel read(BinaryReader reader) {
    final data = reader.read();
    return BookmarkModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, BookmarkModel obj) {
    writer.write(obj.toJson());
  }
}

class DownloadModelAdapter extends TypeAdapter<DownloadModel> {
  @override
  final int typeId = 6;

  @override
  DownloadModel read(BinaryReader reader) {
    final data = reader.read();
    return DownloadModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, DownloadModel obj) {
    writer.write(obj.toJson());
  }
}

class LibraryItemAdapter extends TypeAdapter<LibraryItem> {
  @override
  final int typeId = 7;

  @override
  LibraryItem read(BinaryReader reader) {
    final data = reader.read();
    return LibraryItem.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, LibraryItem obj) {
    writer.write(obj.toJson());
  }
}

class AppSettingsAdapter extends TypeAdapter<AppSettings> {
  @override
  final int typeId = 8;

  @override
  AppSettings read(BinaryReader reader) {
    final data = reader.read();
    return AppSettings.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  void write(BinaryWriter writer, AppSettings obj) {
    writer.write(obj.toJson());
  }
}

class DownloadStatusAdapter extends TypeAdapter<DownloadStatus> {
  @override
  final int typeId = 9;

  @override
  DownloadStatus read(BinaryReader reader) {
    return DownloadStatus.values[reader.read() as int];
  }

  @override
  void write(BinaryWriter writer, DownloadStatus obj) {
    writer.write(obj.index);
  }
}

class ShelfTypeAdapter extends TypeAdapter<ShelfType> {
  @override
  final int typeId = 10;

  @override
  ShelfType read(BinaryReader reader) {
    return ShelfType.values[reader.read() as int];
  }

  @override
  void write(BinaryWriter writer, ShelfType obj) {
    writer.write(obj.index);
  }
}

class ThemeModeAdapter extends TypeAdapter<ThemeMode> {
  @override
  final int typeId = 11;

  @override
  ThemeMode read(BinaryReader reader) {
    return ThemeMode.values[reader.read() as int];
  }

  @override
  void write(BinaryWriter writer, ThemeMode obj) {
    writer.write(obj.index);
  }
}
