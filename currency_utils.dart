/// Supported currency metadata and exact minor-unit formatting/parsing.
class CurrencyInfo {
  final String code;
  final String symbol;
  final String name;
  final int decimals;

  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.name,
    this.decimals = 2,
  });

  int get minorFactor => decimals == 0 ? 1 : 100;
}

class CurrencyUtils {
  CurrencyUtils._();

  static const List<CurrencyInfo> supported = [
    CurrencyInfo(code: 'INR', symbol: '₹', name: 'Indian Rupee', decimals: 2),
    CurrencyInfo(code: 'USD', symbol: '\$', name: 'US Dollar', decimals: 2),
    CurrencyInfo(code: 'EUR', symbol: '€', name: 'Euro', decimals: 2),
    CurrencyInfo(code: 'GBP', symbol: '£', name: 'British Pound', decimals: 2),
    CurrencyInfo(code: 'JPY', symbol: '¥', name: 'Japanese Yen', decimals: 0),
    CurrencyInfo(code: 'SGD', symbol: 'S\$', name: 'Singapore Dollar', decimals: 2),
    CurrencyInfo(code: 'AED', symbol: 'AED ', name: 'UAE Dirham', decimals: 2),
    CurrencyInfo(code: 'AUD', symbol: 'A\$', name: 'Australian Dollar', decimals: 2),
  ];

  static CurrencyInfo of(String code) {
    final upper = code.toUpperCase();
    return supported.firstWhere(
      (c) => c.code == upper,
      orElse: () => CurrencyInfo(code: upper, symbol: '$upper ', name: upper),
    );
  }

  /// Parses a user-entered string like "2400", "2,400.50", "₹9000" into integer minor units.
  /// Returns null if invalid or <= 0 (when allowZero is false).
  static int? parseToMinor(String raw, String currencyCode, {bool allowZero = false}) {
    final info = of(currencyCode);
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '').trim();
    if (cleaned.isEmpty) return null;

    final parts = cleaned.split('.');
    if (parts.length > 2) return null;

    final whole = int.tryParse(parts[0].isEmpty ? '0' : parts[0]);
    if (whole == null) return null;

    int minor = whole * info.minorFactor;
    if (parts.length == 2 && info.decimals > 0) {
      final fracStr = parts[1].padRight(info.decimals, '0').substring(0, info.decimals);
      final frac = int.tryParse(fracStr);
      if (frac == null) return null;
      minor += frac;
    }

    if (!allowZero && minor <= 0) return null;
    if (allowZero && minor < 0) return null;
    return minor;
  }

  /// Formats integer minor units with Indian or international grouping.
  static String formatMinor(
    int minor,
    String currencyCode, {
    bool showPlus = false,
    bool compactWhole = false,
  }) {
    final info = of(currencyCode);
    final isNeg = minor < 0;
    final absMinor = minor.abs();

    String sign = '';
    if (isNeg) {
      sign = '-';
    } else if (showPlus && minor > 0) {
      sign = '+';
    }

    if (info.decimals == 0) {
      final formattedWhole = _groupDigits(absMinor.toString(), indian: info.code == 'INR');
      return '$sign${info.symbol}$formattedWhole';
    }

    final whole = absMinor ~/ info.minorFactor;
    final frac = absMinor % info.minorFactor;
    final formattedWhole = _groupDigits(whole.toString(), indian: info.code == 'INR');

    if (compactWhole && frac == 0) {
      return '$sign${info.symbol}$formattedWhole';
    }

    final fracStr = frac.toString().padLeft(info.decimals, '0');
    return '$sign${info.symbol}$formattedWhole.$fracStr';
  }

  /// Formats major decimal input text without currency symbol (for text field prefill).
  static String minorToInputString(int minor, String currencyCode) {
    final info = of(currencyCode);
    if (info.decimals == 0) return minor.toString();
    final whole = minor ~/ info.minorFactor;
    final frac = minor % info.minorFactor;
    if (frac == 0) return whole.toString();
    return '$whole.${frac.toString().padLeft(info.decimals, '0')}';
  }

  static String _groupDigits(String digits, {required bool indian}) {
    if (digits.length <= 3) return digits;
    if (!indian) {
      final buf = StringBuffer();
      int count = 0;
      for (int i = digits.length - 1; i >= 0; i--) {
        buf.write(digits[i]);
        count++;
        if (count % 3 == 0 && i != 0) buf.write(',');
      }
      return buf.toString().split('').reversed.join();
    }
    // Indian numbering system: 1,23,456
    final lastThree = digits.substring(digits.length - 3);
    final rest = digits.substring(0, digits.length - 3);
    final buf = StringBuffer();
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      buf.write(rest[i]);
      count++;
      if (count % 2 == 0 && i != 0) buf.write(',');
    }
    return '${buf.toString().split('').reversed.join()},$lastThree';
  }
}
