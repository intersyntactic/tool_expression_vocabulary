/// Parameter Names must be non-empty and not greater than 30 chars.
final class ParameterName {
  ParameterName._(this.name);

  static bool _valid(String name) => name.isNotEmpty && name.runes.length <= 30;

  static ParameterName? parse(String name) {
    return _valid(name) ? ParameterName._(name) : null;
  }

  factory ParameterName.of(String name) {
    if (!_valid(name)) {
      throw ArgumentError(
        'ParameterNames cannot be empty or greater than 30 chars.',
      );
    }

    return ParameterName._(name);
  }

  final String name;

  @override
  bool operator ==(Object other) =>
      other is ParameterName && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
