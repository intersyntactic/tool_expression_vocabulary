import 'package:checked_json/checked_json.dart';

import 'bounded_tree.dart';
import 'entries_equal.dart';
import 'items_equal.dart';
import 'parameter_name.dart';
import 'record_key.dart';
import 'value.dart';

/// A question whose answer is a [Value]: worked out by `evaluate`.
sealed class Expression implements BoundedTree {
  const Expression();

  /// This expression as decoded JSON: a `String`, `bool` or `int` for a
  /// [Literal], and a [JsonObject] for every other kind. `parseDecoded` reads
  /// it back, through [JsonValue.parse], as an equal expression.
  Object toJson();
}

/// An expression whose answer is written inside it.
final class Literal extends Expression {
  const Literal(this.value);
  final LiteralValue value;

  @override
  int get nodeCount => 1;

  @override
  int get depth => 1;

  @override
  int get codePointCount => value.codePointCount;

  @override
  Object toJson() => value.toJson();

  @override
  bool operator ==(Object other) => other is Literal && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// The result of [text], converted to lower case.
final class Lower extends Expression {
  Lower._(this.text, TreeSize size)
    : nodeCount = size.nodeCount,
      depth = size.depth,
      codePointCount = size.codePointCount;

  /// The lower case of [text], or null when it would pass [BoundedTree]'s
  /// limits.
  static Lower? withText(Expression text) => switch (measureParent([text])) {
    final size? => Lower._(text, size),
    null => null,
  };

  /// The lower case of [text]. An [ArgumentError] when it would pass
  /// [BoundedTree]'s limits.
  factory Lower({required Expression text}) =>
      withText(text) ?? (throw ArgumentError(overTreeLimits([text]), 'text'));

  final Expression text;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  final int codePointCount;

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
  EndsWith._(this.text, this.suffix, TreeSize size)
    : nodeCount = size.nodeCount,
      depth = size.depth,
      codePointCount = size.codePointCount;

  /// Whether [text] ends with [suffix], or null when it would pass
  /// [BoundedTree]'s limits.
  static EndsWith? withOperands({
    required Expression text,
    required Expression suffix,
  }) => switch (measureParent([text, suffix])) {
    final size? => EndsWith._(text, suffix, size),
    null => null,
  };

  /// Whether [text] ends with [suffix]. An [ArgumentError] when it would
  /// pass [BoundedTree]'s limits.
  factory EndsWith({required Expression text, required Expression suffix}) =>
      withOperands(text: text, suffix: suffix) ??
      (throw ArgumentError(overTreeLimits([text, suffix]), 'text and suffix'));

  final Expression text;
  final Expression suffix;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  final int codePointCount;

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

/// [then] when [condition] is true, and [otherwise] when it is false.
final class If extends Expression {
  If._(this.condition, this.then, this.otherwise, TreeSize size)
    : nodeCount = size.nodeCount,
      depth = size.depth,
      codePointCount = size.codePointCount;

  /// [then] or [otherwise] by [condition], or null when it would pass
  /// [BoundedTree]'s limits.
  static If? withOperands({
    required Expression condition,
    required Expression then,
    required Expression otherwise,
  }) => switch (measureParent([condition, then, otherwise])) {
    final size? => If._(condition, then, otherwise, size),
    null => null,
  };

  /// [then] or [otherwise] by [condition]. An [ArgumentError] when it would
  /// pass [BoundedTree]'s limits.
  factory If({
    required Expression condition,
    required Expression then,
    required Expression otherwise,
  }) =>
      withOperands(condition: condition, then: then, otherwise: otherwise) ??
      (throw ArgumentError(
        overTreeLimits([condition, then, otherwise]),
        'condition, then and otherwise',
      ));

  final Expression condition;
  final Expression then;
  final Expression otherwise;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  final int codePointCount;

  @override
  JsonObject toJson() => JsonObject.of({
    'if': {
      'condition': condition.toJson(),
      'then': then.toJson(),
      'otherwise': otherwise.toJson(),
    },
  });

  @override
  bool operator ==(Object other) =>
      other is If &&
      other.condition == condition &&
      other.then == then &&
      other.otherwise == otherwise;

  @override
  int get hashCode => Object.hash(condition, then, otherwise);
}

/// A reference to the tool's [parameter]; filling the template replaces it
/// with the argument the call supplied.
final class ParameterReference extends Expression {
  ParameterReference({required this.parameter});

  final ParameterName parameter;

  @override
  int get nodeCount => 1;

  @override
  int get depth => 1;

  @override
  int get codePointCount => parameter.name.runes.length;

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
  ListOf._(this.items, TreeSize size)
    : nodeCount = size.nodeCount,
      depth = size.depth,
      codePointCount = size.codePointCount;

  /// The most items a list holds: as many as the [ListValue] it works out
  /// to.
  static const maxItems = ListValue.maxItems;

  /// A list of [items], or null when there are more than [maxItems] or the
  /// list would pass [BoundedTree]'s limits.
  static ListOf? withItems(List<Expression> items) {
    if (items.length > maxItems) return null;
    final copy = List<Expression>.unmodifiable(items);
    return switch (measureParent(copy)) {
      final size? => ListOf._(copy, size),
      null => null,
    };
  }

  /// A list of [items]. An [ArgumentError] when there are more than
  /// [maxItems] or the list would pass [BoundedTree]'s limits.
  factory ListOf({required List<Expression> items}) =>
      withItems(items) ?? (throw overLimit(items, maxItems, 'items'));

  final List<Expression> items;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  final int codePointCount;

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
  RecordOf._(this.entries, TreeSize size)
    : nodeCount = size.nodeCount,
      depth = size.depth,
      codePointCount = size.codePointCount;

  /// The most entries a record holds: as many as the [RecordValue] it works
  /// out to.
  static const maxEntries = RecordValue.maxEntries;

  /// A record of [entries], or null when there are more than [maxEntries]
  /// or the record would pass [BoundedTree]'s limits.
  static RecordOf? withEntries(Map<RecordKey, Expression> entries) {
    if (entries.length > maxEntries) return null;
    final copy = Map<RecordKey, Expression>.unmodifiable(entries);
    return switch (measureParent(
      copy.values,
      ownCodePoints: codePointsOfKeys(copy.keys.map((k) => k.key)),
    )) {
      final size? => RecordOf._(copy, size),
      null => null,
    };
  }

  /// A record of [entries]. An [ArgumentError] when there are more than
  /// [maxEntries] or the record would pass [BoundedTree]'s limits.
  factory RecordOf({required Map<RecordKey, Expression> entries}) =>
      withEntries(entries) ??
      (throw overLimit(
        entries.values.toList(),
        maxEntries,
        'entries',
        ownCodePoints: codePointsOfKeys(entries.keys.map((k) => k.key)),
      ));

  final Map<RecordKey, Expression> entries;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  final int codePointCount;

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
