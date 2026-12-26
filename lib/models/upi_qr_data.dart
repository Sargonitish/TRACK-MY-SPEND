import 'package:flutter/foundation.dart';

@immutable
class UpiQrData {
  const UpiQrData({
    required this.rawUri,
    required this.upiId,
    required this.payeeName,
    required this.isMerchant,
    required this.isSigned,
    this.fixedAmountPaise,
    this.merchantCode,
    this.transactionNote,
  });

  final String rawUri;
  final String upiId;
  final String payeeName;
  final bool isMerchant;
  final bool isSigned;
  final int? fixedAmountPaise;
  final String? merchantCode;
  final String? transactionNote;

  bool get hasFixedAmount => fixedAmountPaise != null && fixedAmountPaise! > 0;
}

@immutable
class InstalledUpiApp {
  const InstalledUpiApp({
    required this.packageName,
    required this.appName,
  });

  final String packageName;
  final String appName;

  factory InstalledUpiApp.fromMap(Map<Object?, Object?> map) {
    return InstalledUpiApp(
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? 'UPI App',
    );
  }
}
