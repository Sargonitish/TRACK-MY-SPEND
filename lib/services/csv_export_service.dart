import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';

class CsvExportService {
  CsvExportService._();

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  /// Builds an RFC-4180 compliant CSV string for the given expenses.
  static String buildCsv({
    required List<Expense> expenses,
    required Map<String, SpendCategory> categoryMap,
  }) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Date,Time,Category,Amount (INR),Method,Status,Payee,UPI ID,Note',
    );

    for (final e in expenses) {
      final categoryName = categoryMap[e.categoryId]?.name ?? 'Other';
      final amountRupees = (e.amountPaise / 100.0).toStringAsFixed(2);
      final row = <String>[
        _dateFormat.format(e.dateTime),
        _timeFormat.format(e.dateTime),
        categoryName,
        amountRupees,
        e.method.name.toUpperCase(),
        e.status.name,
        e.payeeName ?? '',
        e.upiId ?? '',
        e.note ?? '',
      ];
      buffer.writeln(row.map(_escapeField).join(','));
    }

    return buffer.toString();
  }

  static String _escapeField(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      final escaped = value.replaceAll('"', '""');
      return '"$escaped"';
    }
    return value;
  }

  /// Writes the CSV to a temporary file and opens Android's share sheet.
  static Future<File> exportAndShare({
    required List<Expense> expenses,
    required List<SpendCategory> categories,
    required String fileNamePrefix,
  }) async {
    final categoryMap = <String, SpendCategory>{
      for (final c in categories) c.id: c,
    };
    final csv = buildCsv(expenses: expenses, categoryMap: categoryMap);
    final dir = await getTemporaryDirectory();
    final safePrefix = fileNamePrefix
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '_');
    final file = File(p.join(dir.path, '${safePrefix}_expenses.csv'));
    await file.writeAsString(csv, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'text/csv')],
        subject: 'SpendTrack expenses ($fileNamePrefix)',
        text: 'Exported ${expenses.length} expenses from SpendTrack.',
      ),
    );
    return file;
  }
}
