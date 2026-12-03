/// What an expression works out to.
sealed class Value {
  const Value();
}

/// True or false.
final class Boolean extends Value {
  final bool value;
  const Boolean(this.value);

  @override
  bool operator ==(Object other) {
    return other is Boolean && other.value == value;
  }

  @override
  int get hashCode => value.hashCode;
}

/// A piece of text.
final class Text extends Value {
  final String text;
  const Text(this.text);

  @override
  bool operator ==(Object other) {
    return other is Text && other.text == text;
  }

  @override
  int get hashCode => text.hashCode;
}
