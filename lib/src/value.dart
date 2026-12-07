import 'package:checked_json/checked_json.dart';

import 'bounded_tree.dart';
import 'entries_equal.dart';
import 'items_equal.dart';
import 'read_value.dart';
import 'record_key.dart';

/// What an expression works out to.
sealed class Value implements BoundedTree {
  const Value();

  /// The value the decoded JSON [json] holds, such as an argument a model
  /// sent: a string, boolean, whole number, array or object.
  ///
  /// This reads data, never an expression: `{"lower": {"text": "A"}}` is a
  /// [RecordValue] with one entry, not an operation. A [FormatException],
  /// naming where as a JSON Pointer, for null, a fraction, a number past
  /// ±[WholeNumber.max], text over [Text.maxLength] code points, an array or
  /// object over its cap, an object key that isn't a [RecordKey], or a tree
  /// past [BoundedTree]'s limits.
  factory Value.fromJson(Object? json) => readValue(json, '');

  /// This value as decoded JSON, which [Value.fromJson] reads back as an
  /// equal value.
  Object toJson();
}

/// A value an expression can hold written inside it, as a `Literal` does:
/// written bare in JSON, as a string, boolean or number.
sealed class LiteralValue extends Value {
  const LiteralValue();

  @override
  int get nodeCount => 1;

  @override
  int get depth => 1;
}

/// True or false.
final class Boolean extends LiteralValue {
  final bool value;
  const Boolean(this.value);

  @override
  bool toJson() => value;

  @override
  bool operator ==(Object other) {
    return other is Boolean && other.value == value;
  }

  @override
  int get hashCode => value.hashCode;
}

/// A piece of text, at most [maxLength] code points.
final class Text extends LiteralValue {
  const Text._(this.text);

  /// The most code points a text holds. At most 4 bytes each in UTF-8, so
  /// a text is at most 64 KiB.
  static const maxLength = 16384;

  /// The text [text], or null when it is over [maxLength] code points.
  static Text? parse(String text) =>
      // A string never holds more code points than UTF-16 code units, so
      // the cheap length settles most texts without counting.
      text.length <= maxLength || text.runes.length <= maxLength
      ? Text._(text)
      : null;

  /// The text [text]. An [ArgumentError] when it is over [maxLength] code
  /// points.
  factory Text(String text) =>
      parse(text) ??
      (throw ArgumentError.value(
        text.runes.length,
        'text',
        'is over $maxLength code points',
      ));

  final String text;

  @override
  String toJson() => text;

  @override
  bool operator ==(Object other) {
    return other is Text && other.text == text;
  }

  @override
  int get hashCode => text.hashCode;
}

/// A whole number from -[max] to [max].
final class WholeNumber extends LiteralValue {
  const WholeNumber._(this.value);

  /// 2^53 - 1, the largest whole number every platform holds exactly; a web
  /// build reads anything past it as the nearest double.
  static const max = 9007199254740991;

  static bool _valid(int value) => value >= -max && value <= max;

  /// The whole number [value], or null when it is past ±[max].
  static WholeNumber? parse(int value) =>
      _valid(value) ? WholeNumber._(value) : null;

  /// The whole number [value]. An [ArgumentError] when it is past ±[max].
  factory WholeNumber.of(int value) =>
      parse(value) ??
      (throw ArgumentError.value(value, 'value', 'is past ±$max'));

  final int value;

  @override
  int toJson() => value;

  @override
  bool operator ==(Object other) =>
      other is WholeNumber && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Up to [maxItems] values in order.
final class ListValue extends Value {
  ListValue._(this.items, this.nodeCount, this.depth);

  /// The most items a list holds.
  static const maxItems = 100;

  /// A copy of [items] that no one can change, or null when there are more
  /// than [maxItems] or the list would pass [BoundedTree]'s limits.
  static ListValue? withItems(List<Value> items) {
    if (items.length > maxItems) return null;
    final copy = List<Value>.unmodifiable(items);
    return switch (measureParent(copy)) {
      (:final nodeCount, :final depth)? => ListValue._(copy, nodeCount, depth),
      null => null,
    };
  }

  /// A copy of [items] that no one can change. An [ArgumentError] when
  /// there are more than [maxItems] or the list would pass [BoundedTree]'s
  /// limits.
  factory ListValue(List<Value> items) =>
      withItems(items) ??
      (throw ArgumentError.value(
        items.length,
        'items',
        'is over $maxItems, or makes $overTreeLimits',
      ));

  final List<Value> items;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  List<Object> toJson() => [for (final item in items) item.toJson()];

  @override
  bool operator ==(Object other) =>
      other is ListValue && itemsEqual(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}

/// Up to [maxEntries] values under keys.
final class RecordValue extends Value {
  RecordValue._(this.entries, this.nodeCount, this.depth);

  /// The most entries a record holds.
  static const maxEntries = 100;

  /// A copy of [entries] that no one can change, or null when there are
  /// more than [maxEntries] or the record would pass [BoundedTree]'s limits.
  static RecordValue? withEntries(Map<RecordKey, Value> entries) {
    if (entries.length > maxEntries) return null;
    final copy = Map<RecordKey, Value>.unmodifiable(entries);
    return switch (measureParent(copy.values)) {
      (:final nodeCount, :final depth)? => RecordValue._(
        copy,
        nodeCount,
        depth,
      ),
      null => null,
    };
  }

  /// A copy of [entries] that no one can change. An [ArgumentError] when
  /// there are more than [maxEntries] or the record would pass
  /// [BoundedTree]'s limits.
  factory RecordValue(Map<RecordKey, Value> entries) =>
      withEntries(entries) ??
      (throw ArgumentError.value(
        entries.length,
        'entries',
        'is over $maxEntries, or makes $overTreeLimits',
      ));

  final Map<RecordKey, Value> entries;

  @override
  final int nodeCount;

  @override
  final int depth;

  @override
  JsonObject toJson() => JsonObject.of({
    for (final MapEntry(:key, :value) in entries.entries)
      key.key: value.toJson(),
  });

  @override
  bool operator ==(Object other) =>
      other is RecordValue && entriesEqual(other.entries, entries);

  @override
  int get hashCode => entriesHash(entries);
}
