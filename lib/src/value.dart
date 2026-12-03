/// What an expression works out to.
sealed class Value {
  const Value();
}

/// True or false.
final class Boolean extends Value {
  final bool value;
  const Boolean(this.value);
}

/// A piece of text.
final class Text extends Value {
  final String text;
  const Text(this.text);
}
