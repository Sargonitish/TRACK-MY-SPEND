import 'package:flutter/foundation.dart';

enum PaymentMethod {
  upi,
  cash;

  String get storageValue => name;

  static PaymentMethod fromStorage(String value) {
    return PaymentMethod.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PaymentMethod.cash,
    );
  }
}

enum PaymentStatus {
  success,
  failed,
  pending;

  String get storageValue => name;

  static PaymentStatus fromStorage(String value) {
    return PaymentStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PaymentStatus.pending,
    );
  }
}

@immutable
class Expense {
  const Expense({
    required this.id,
    required this.amountPaise,
    required this.categoryId,
    required this.method,
    required this.status,
    required this.dateTime,
    this.note,
    this.payeeName,
    this.upiId,
  });

  final String id;
  final int amountPaise;
  final String categoryId;
  final String? note;
  final String? payeeName;
  final String? upiId;
  final PaymentMethod method;
  final PaymentStatus status;
  final DateTime dateTime;

  Expense copyWith({
    String? id,
    int? amountPaise,
    String? categoryId,
    String? note,
    bool clearNote = false,
    String? payeeName,
    bool clearPayeeName = false,
    String? upiId,
    bool clearUpiId = false,
    PaymentMethod? method,
    PaymentStatus? status,
    DateTime? dateTime,
  }) {
    return Expense(
      id: id ?? this.id,
      amountPaise: amountPaise ?? this.amountPaise,
      categoryId: categoryId ?? this.categoryId,
      note: clearNote ? null : (note ?? this.note),
      payeeName: clearPayeeName ? null : (payeeName ?? this.payeeName),
      upiId: clearUpiId ? null : (upiId ?? this.upiId),
      method: method ?? this.method,
      status: status ?? this.status,
      dateTime: dateTime ?? this.dateTime,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'amountPaise': amountPaise,
      'categoryId': categoryId,
      'note': note,
      'payeeName': payeeName,
      'upiId': upiId,
      'method': method.storageValue,
      'status': status.storageValue,
      'dateTime': dateTime.millisecondsSinceEpoch,
    };
  }

  factory Expense.fromMap(Map<String, Object?> map) {
    return Expense(
      id: map['id']! as String,
      amountPaise: map['amountPaise']! as int,
      categoryId: map['categoryId']! as String,
      note: map['note'] as String?,
      payeeName: map['payeeName'] as String?,
      upiId: map['upiId'] as String?,
      method: PaymentMethod.fromStorage(map['method']! as String),
      status: PaymentStatus.fromStorage(map['status']! as String),
      dateTime: DateTime.fromMillisecondsSinceEpoch(map['dateTime']! as int),
    );
  }
}
