/// How Ruddr writes a count in words (S202): the one way the server's
/// lines and the app's say a large one, its thousands set apart. Apart from
/// the client's main library, as it holds no protocol.
library;

/// [value] with its thousands apart, as `250,000`.
String withThousands(int value) {
  final digits = '$value';
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  return grouped.toString();
}
