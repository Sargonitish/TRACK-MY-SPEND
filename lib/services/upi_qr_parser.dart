import 'package:spendtrack/models/upi_qr_data.dart';
import 'package:spendtrack/services/currency_formatter.dart';

class UpiQrParseException implements Exception {
  const UpiQrParseException(this.message);
  final String message;

  @override
  String toString() => message;
}

class UpiQrParser {
  UpiQrParser._();

  /// Parses and validates a UPI QR payload (upi://pay?... ).
  /// Throws [UpiQrParseException] if the payload is not a valid UPI QR.
  static UpiQrData parse(String rawPayload) {
    final trimmed = rawPayload.trim();
    if (trimmed.isEmpty) {
      throw const UpiQrParseException('QR code is empty.');
    }

    final Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } on FormatException {
      throw const UpiQrParseException('This QR code is not a valid UPI link.');
    }

    if (uri.scheme.toLowerCase() != 'upi' || uri.host.toLowerCase() != 'pay') {
      throw const UpiQrParseException(
        'Not a UPI payment QR code (expected upi://pay).',
      );
    }

    // Read query params case-insensitively.
    final params = <String, String>{};
    uri.queryParameters.forEach((key, value) {
      params[key.toLowerCase()] = value.trim();
    });

    final pa = params['pa'] ?? '';
    if (pa.isEmpty || !pa.contains('@') || pa.startsWith('@') || pa.endsWith('@')) {
      throw const UpiQrParseException(
        'UPI QR is missing a valid payee UPI ID.',
      );
    }

    final pnRaw = params['pn'] ?? '';
    final payeeName = pnRaw.isNotEmpty ? pnRaw : pa;

    int? fixedAmountPaise;
    final amRaw = params['am'] ?? '';
    if (amRaw.isNotEmpty) {
      fixedAmountPaise = CurrencyFormatter.parseRupeesToPaise(amRaw);
    }

    final sign = params['sign'] ?? '';
    final isSigned = sign.isNotEmpty;

    final mc = params['mc'] ?? '';
    final orgId = params['orgid'] ?? '';
    final mode = params['mode'] ?? '';
    final tr = params['tr'] ?? '';
    final tn = params['tn'] ?? '';

    final hasValidMc = mc.isNotEmpty && mc != '0000';
    final isMerchant = hasValidMc ||
        orgId.isNotEmpty ||
        isSigned ||
        tr.isNotEmpty ||
        mode == '02' ||
        mode == '04';

    return UpiQrData(
      rawUri: trimmed,
      upiId: pa,
      payeeName: payeeName,
      isMerchant: isMerchant,
      isSigned: isSigned,
      fixedAmountPaise: fixedAmountPaise,
      merchantCode: hasValidMc ? mc : null,
      transactionNote: tn.isNotEmpty ? tn : null,
    );
  }

  /// Builds the UPI URI to send to the UPI app:
  /// - Always preserves all original QR query parameters verbatim.
  /// - Adds `am` (and `cu=INR` if missing) ONLY if the QR has no fixed amount
  ///   AND is NOT signed.
  static String buildLaunchUri(UpiQrData qr, {int? amountPaise}) {
    if (qr.hasFixedAmount || qr.isSigned) {
      return qr.rawUri;
    }
    if (amountPaise == null || amountPaise <= 0) {
      return qr.rawUri;
    }

    // Remove any empty `am=` parameter (e.g. `am=&` or trailing `&am=`) so the
    // UPI app never sees duplicate `am` keys.
    var baseUri = qr.rawUri
        .replaceAllMapped(
          RegExp(r'([?&])am=(?=&|$)', caseSensitive: false),
          (m) => m.group(1) ?? '',
        )
        .replaceAll('?&', '?')
        .replaceAll('&&', '&');
    if (baseUri.endsWith('&') || baseUri.endsWith('?')) {
      baseUri = baseUri.substring(0, baseUri.length - 1);
    }

    final amountStr = (amountPaise / 100.0).toStringAsFixed(2);
    final separator = baseUri.contains('?') ? '&' : '?';
    var result = '$baseUri${separator}am=$amountStr';

    final hasCurrency =
        RegExp(r'[?&]cu=[^&]+', caseSensitive: false).hasMatch(result);
    if (!hasCurrency) {
      result = '$result&cu=INR';
    }
    return result;
  }
}
