/// The name of one entry in a record: 1 to [maxLength] code points.
final class RecordKey {
  RecordKey._(this.key);

  /// The most code points a key holds.
  static const maxLength = 64;

  static bool _valid(String key) =>
      key.isNotEmpty && key.runes.length <= maxLength;

  /// The key [key] spells, or null when it is empty or over [maxLength].
  static RecordKey? parse(String key) => _valid(key) ? RecordKey._(key) : null;

  /// The key [key]. An [ArgumentError] when it is empty or over [maxLength].
  factory RecordKey.of(String key) =>
      parse(key) ??
      (throw ArgumentError.value(
        key,
        'key',
        'must be 1 to $maxLength code points',
      ));

  final String key;

  /// The code points of text this key adds to the record that holds it.
  int get codePointCount => key.runes.length;

  @override
  bool operator ==(Object other) => other is RecordKey && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => key;
}
