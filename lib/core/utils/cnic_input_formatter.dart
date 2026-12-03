import 'package:flutter/services.dart';

/// Live CNIC formatter for Pakistani CNIC numbers.
///
/// Formats digits into the pattern: `XXXXX-XXXXXXX-X`
/// Example: typing `3421151288190` produces `34211-5128819-0`.
///
/// Behaviour:
///   - Only digits are allowed (letters/symbols are rejected).
///   - Maximum 13 digits accepted.
///   - Dashes are auto-inserted after the 5th and 12th digits.
///   - Backspace works naturally — deleting across a dash removes it.
///   - Handles pasted input too (strips non-digits before formatting).
class CnicInputFormatter extends TextInputFormatter {
  static const int _maxDigits = 13;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // 1) Strip everything that is not a digit
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    // 2) Enforce max length
    final limited =
        digits.length > _maxDigits ? digits.substring(0, _maxDigits) : digits;

    // 3) Build the formatted string
    final buffer = StringBuffer();
    for (int i = 0; i < limited.length; i++) {
      if (i == 5 || i == 12) {
        buffer.write('-');
      }
      buffer.write(limited[i]);
    }
    final formatted = buffer.toString();

    // 4) Keep cursor at end (simplest, works well for numeric input)
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
