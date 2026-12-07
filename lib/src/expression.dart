import 'package:checked_json/checked_json.dart';

import 'entries_equal.dart';
import 'items_equal.dart';
import 'parameter_name.dart';
import 'record_key.dart';
import 'value.dart';

/// A question whose answer is a [Value]: worked out by `evaluate`.
sealed class Expression {
  const Expression();

  /// This expression as decoded JSON, which `parseDecoded` reads back as an
  /// equal expression: a `String`, `bool` or `int` for a [Literal], and a
  /// [JsonObject] for every other kind.
  Object toJson();
}

/// An expression whose answer is written inside it.
final class Literal extends Expression {
  const Literal(this.value);
  final LiteralValue value;

  @override
  Object toJson() => switch (value) {
    Text(:final text) => text,
    Boolean(value: final b) => b,
    WholeNumber(value: final n) => n,
  };

  @override
  bool operator ==(Object other) => other is Literal && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// The result of [text], converted to lower case.
final class Lower extends Expression {
  const Lower({required this.text});
  final Expression text;

  @override
  JsonObject toJson() => JsonObject.of({
    'lower': {'text': text.toJson()},
  });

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
  JsonObject toJson() => JsonObject.of({
    'endsWith': {'text': text.toJson(), 'suffix': suffix.toJson()},
  });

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
  JsonObject toJson() => JsonObject.of({
    'parameterReference': {'parameter': parameter.name},
  });

  @override
  bool operator ==(Object other) =>
      other is ParameterReference && other.parameter == parameter;

  @override
  int get hashCode => parameter.hashCode;
}

/// A list of the answers of [items], in order.
final class ListOf extends Expression {
  ListOf._(List<Expression> items) : items = List.unmodifiable(items);

  /// The most items a list holds.
  static const maxItems = 100;

  /// A list of [items], or null when there are more than [maxItems].
  static ListOf? withItems(List<Expression> items) =>
      items.length <= maxItems ? ListOf._(items) : null;

  /// A list of [items]. An [ArgumentError] when there are more than
  /// [maxItems].
  factory ListOf({required List<Expression> items}) =>
      withItems(items) ??
      (throw ArgumentError.value(items.length, 'items', 'is over $maxItems'));

  final List<Expression> items;

  @override
  JsonObject toJson() => JsonObject.of({
    'listOf': {
      'items': [for (final item in items) item.toJson()],
    },
  });

  @override
  bool operator ==(Object other) =>
      other is ListOf && itemsEqual(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}

/// A record whose entry under each key is the answer of that key's
/// expression in [entries].
final class RecordOf extends Expression {
  RecordOf._(Map<RecordKey, Expression> entries)
    : entries = Map.unmodifiable(entries);

  /// The most entries a record holds.
  static const maxEntries = 100;

  /// A record of [entries], or null when there are more than [maxEntries].
  static RecordOf? withEntries(Map<RecordKey, Expression> entries) =>
      entries.length <= maxEntries ? RecordOf._(entries) : null;

  /// A record of [entries]. An [ArgumentError] when there are more than
  /// [maxEntries].
  factory RecordOf({required Map<RecordKey, Expression> entries}) =>
      withEntries(entries) ??
      (throw ArgumentError.value(
        entries.length,
        'entries',
        'is over $maxEntries',
      ));

  final Map<RecordKey, Expression> entries;

  @override
  JsonObject toJson() => JsonObject.of({
    'recordOf': {
      'entries': {
        for (final MapEntry(:key, :value) in entries.entries)
          key.key: value.toJson(),
      },
    },
  });

  @override
  bool operator ==(Object other) =>
      other is RecordOf && entriesEqual(other.entries, entries);

  @override
  int get hashCode => entriesHash(entries);
}
