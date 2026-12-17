import 'package:checked_json/checked_json.dart' show isInterchangeText;

import 'text_rules.dart';

/// The name of one entry in a record: 1 to [maxGraphemeClusters] grapheme
/// clusters, at most [maxCodePoints] code points, and [isInterchangeText].
final class RecordKey {
  RecordKey._(this.key);

  /// The most grapheme clusters a key holds, as people count characters.
  static const maxGraphemeClusters = 64;

  /// The most code points a key holds, however few clusters they make.
  static const maxCodePoints = 256;

  /// The key [key] spells, or null when it breaks [rules].
  static RecordKey? parse(String key) =>
      nameKeepsRules(
        key,
        maxGraphemeClusters: maxGraphemeClusters,
        maxCodePoints: maxCodePoints,
      )
      ? RecordKey._(key)
      : null;

  /// The key [key]. An [ArgumentError] when it breaks [rules].
  factory RecordKey.of(String key) =>
      parse(key) ?? (throw ArgumentError.value(key, 'key', rules));

  /// The rules a key keeps, in the words a refusal uses.
  static const rules =
      'must be 1 to $maxGraphemeClusters grapheme clusters '
      'and at most $maxCodePoints code points, with $noRefusedCharacters';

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
