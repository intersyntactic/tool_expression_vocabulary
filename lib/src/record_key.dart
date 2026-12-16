import 'name_length.dart';

/// The name of one entry in a record: 1 to [maxGraphemeClusters] grapheme
/// clusters, and at most [maxCodePoints] code points.
final class RecordKey {
  RecordKey._(this.key);

  /// The most grapheme clusters a key holds, as people count characters.
  static const maxGraphemeClusters = 64;

  /// The most code points a key holds, however few clusters they make.
  static const maxCodePoints = 256;

  /// The key [key] spells, or null when it is empty or over a limit.
  static RecordKey? parse(String key) =>
      nameWithinLimits(
        key,
        maxGraphemeClusters: maxGraphemeClusters,
        maxCodePoints: maxCodePoints,
      )
      ? RecordKey._(key)
      : null;

  /// The key [key]. An [ArgumentError] when it is empty or over a limit.
  factory RecordKey.of(String key) =>
      parse(key) ?? (throw ArgumentError.value(key, 'key', limits));

  /// The limits a key keeps, in the words a refusal uses.
  static const limits =
      'must be 1 to $maxGraphemeClusters grapheme clusters '
      'and at most $maxCodePoints code points';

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
