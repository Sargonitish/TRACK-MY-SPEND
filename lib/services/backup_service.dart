import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/models/user_profile.dart';

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class SpendTrackBackup {
  const SpendTrackBackup({
    required this.version,
    required this.profile,
    required this.categories,
    required this.expenses,
    this.upiCategoryMap = const <String, String>{},
  });

  final int version;
  final UserProfile profile;
  final List<SpendCategory> categories;
  final List<Expense> expenses;
  final Map<String, String> upiCategoryMap;
}

class BackupService {
  BackupService._();

  static const int kBackupFormatVersion = 2;

  static String encodeBackupJson({
    required UserProfile profile,
    required List<SpendCategory> categories,
    required List<Expense> expenses,
    Map<String, String> upiCategoryMap = const <String, String>{},
  }) {
    final payload = <String, Object?>{
      'app': 'SpendTrack',
      'version': kBackupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': profile.toJson(),
      'categories': categories.map((c) => c.toMap()).toList(),
      'expenses': expenses.map((e) => e.toMap()).toList(),
      'upiCategoryMap': upiCategoryMap,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static SpendTrackBackup decodeBackupJson(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const BackupException('Selected file is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupException('Backup file format is invalid.');
    }

    final rawVersion = decoded['version'];
    if (rawVersion is! int || rawVersion < 1) {
      throw const BackupException('Backup file is missing a valid version.');
    }

    final rawCategories = decoded['categories'];
    final rawExpenses = decoded['expenses'];
    if (rawCategories is! List || rawExpenses is! List) {
      throw const BackupException(
        'Backup file is missing categories or expenses.',
      );
    }

    try {
      final profileMap = decoded['profile'];
      final profile = profileMap is Map<String, dynamic>
          ? UserProfile.fromJson(profileMap.cast<String, Object?>())
          : const UserProfile();

      final categories = rawCategories
          .map((item) => SpendCategory.fromMap(
                (item as Map<String, dynamic>).cast<String, Object?>(),
              ))
          .toList();

      if (categories.isEmpty) {
        throw const BackupException(
          'Backup file must contain at least one category.',
        );
      }

      final expenses = rawExpenses
          .map((item) => Expense.fromMap(
                (item as Map<String, dynamic>).cast<String, Object?>(),
              ))
          .toList();

      final rawUpiMap = decoded['upiCategoryMap'];
      final upiCategoryMap = <String, String>{};
      if (rawUpiMap is Map<String, dynamic>) {
        rawUpiMap.forEach((key, value) {
          if (value is String && key.trim().isNotEmpty) {
            upiCategoryMap[key] = value;
          }
        });
      }

      return SpendTrackBackup(
        version: rawVersion,
        profile: profile,
        categories: categories,
        expenses: expenses,
        upiCategoryMap: upiCategoryMap,
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
        'Backup file contains corrupted or unsupported records.',
      );
    }
  }

  static Future<File> exportBackupAndShare({
    required UserProfile profile,
    required List<SpendCategory> categories,
    required List<Expense> expenses,
    Map<String, String> upiCategoryMap = const <String, String>{},
  }) async {
    final jsonString = encodeBackupJson(
      profile: profile,
      categories: categories,
      expenses: expenses,
      upiCategoryMap: upiCategoryMap,
    );
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File(p.join(dir.path, 'spendtrack_backup_$stamp.json'));
    await file.writeAsString(jsonString, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'application/json')],
        subject: 'SpendTrack Backup ($stamp)',
        text: 'SpendTrack local backup (${expenses.length} expenses).',
      ),
    );
    return file;
  }

  static Future<SpendTrackBackup?> pickAndReadBackupFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['json'],
    );
    if (files.isEmpty) return null;

    final picked = files.first;
    final path = picked.path;
    if (path == null || path.isEmpty) {
      throw const BackupException('Could not read the selected file.');
    }
    final content = await File(path).readAsString();

    return decodeBackupJson(content);
  }
}
