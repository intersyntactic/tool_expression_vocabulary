import 'package:checked_json/checked_json.dart' show isInterchangeText;

import 'text_rules.dart';

/// The name of a parameter a tool declares: 1 to [maxGraphemeClusters]
/// grapheme clusters, at most [maxCodePoints] code points, and
/// [isInterchangeText].
final class ParameterName {
  ParameterName._(this.name);

  /// The most grapheme clusters a name holds, as people count characters.
  static const maxGraphemeClusters = 30;

  /// The most code points a name holds, however few clusters they make.
  static const maxCodePoints = 120;

  /// The name [name] spells, or null when it breaks [rules].
  static ParameterName? parse(String name) =>
      nameKeepsRules(
        name,
        maxGraphemeClusters: maxGraphemeClusters,
        maxCodePoints: maxCodePoints,
      )
      ? ParameterName._(name)
      : null;

  /// The name [name]. An [ArgumentError] when it breaks [rules].
  factory ParameterName.of(String name) =>
      parse(name) ?? (throw ArgumentError.value(name, 'name', rules));

  /// The rules a name keeps, in the words a refusal uses.
  static const rules =
      'must be 1 to $maxGraphemeClusters grapheme clusters '
      'and at most $maxCodePoints code points, with $noRefusedCharacters';

  final String name;

  @override
  bool operator ==(Object other) =>
      other is ParameterName && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => name;
}
