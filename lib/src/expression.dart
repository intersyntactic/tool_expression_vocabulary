import 'value.dart';

/// A question whose answer is a [Value]: worked out by `evaluate`.
sealed class Expression {
  const Expression();
}

/// An expression whose answer is written inside it.
final class Literal extends Expression {
  const Literal(this.value);
  final Value value;

  @override
  bool operator ==(Object other) {
    return other is Literal && other.value == value;
  }

  @override
  int get hashCode => value.hashCode;
}

/// The result of [expression], converted to lower case.
final class Lower extends Expression {
  const Lower(this.expression);
  final Expression expression;

  @override
  bool operator ==(Object other) {
    return other is Lower && other.expression == expression;
  }

  @override
  int get hashCode => expression.hashCode;
}

/// Whether [text] ends with [suffix].
final class EndsWith extends Expression {
  const EndsWith({required this.text, required this.suffix});
  final Expression text;
  final Expression suffix;

  @override
  bool operator ==(Object other) {
    return other is EndsWith && other.text == text && other.suffix == suffix;
  }

  @override
  int get hashCode => Object.hash(text, suffix);
}
