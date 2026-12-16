/// The name of a parameter a tool declares: 1 to [maxLength] code points.
final class ParameterName {
  ParameterName._(this.name);

  /// The most code points a name holds.
  static const maxLength = 30;

  static bool _valid(String name) =>
      name.isNotEmpty && name.runes.length <= maxLength;

  /// The name [name] spells, or null when it is empty or over [maxLength].
  static ParameterName? parse(String name) =>
      _valid(name) ? ParameterName._(name) : null;

  /// The name [name]. An [ArgumentError] when it is empty or over
  /// [maxLength].
  factory ParameterName.of(String name) =>
      parse(name) ??
      (throw ArgumentError.value(
        name,
        'name',
        'must be 1 to $maxLength code points',
      ));

  final String name;

  @override
  bool operator ==(Object other) =>
      other is ParameterName && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => name;
}
