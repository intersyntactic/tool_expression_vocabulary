import 'value.dart';
import 'parameter_name.dart';

/// A question whose answer is a [Value]: worked out by `evaluate`.
sealed class Expression {
  const Expression();
}

/// An expression whose answer is written inside it.
final class Literal extends Expression {
  const Literal(this.value);
  final Value value;

  @override
  bool operator ==(Object other) => other is Literal && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// The result of [expression], converted to lower case.
final class Lower extends Expression {
  const Lower({required this.text});
  final Expression text;

  @override
  bool operator ==(Object other) => other is Lower && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// Whether [text] ends with [suffix].
final class EndsWith extends Expression {
  const EndsWith({required this.text, required this.suffix});
  final Expression text;
  final Expression suffix;

  @override
  bool operator ==(Object other) =>
      other is EndsWith && other.text == text && other.suffix == suffix;

  @override
  int get hashCode => Object.hash(text, suffix);
}

/// A reference to the tool's [parameter]; filling the template replaces it
/// with the argument the call supplied.
final class ParameterReference extends Expression {
  ParameterReference({required this.parameter});

  final ParameterName parameter;

  @override
  bool operator ==(Object other) =>
      other is ParameterReference && other.parameter == parameter;

  @override
  int get hashCode => parameter.hashCode;
}
