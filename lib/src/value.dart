import 'entries_equal.dart';
import 'items_equal.dart';
import 'record_key.dart';

/// What an expression works out to.
sealed class Value {
  const Value();
}

/// A value an expression can hold written inside it, as a `Literal` does:
/// written bare in JSON, as a string, boolean or number.
sealed class LiteralValue extends Value {
  const LiteralValue();
}

/// True or false.
final class Boolean extends LiteralValue {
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
final class Text extends LiteralValue {
  final String text;
  const Text(this.text);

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
  bool operator ==(Object other) =>
      other is WholeNumber && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Values in order.
final class ListValue extends Value {
  /// A copy of [items] that no one can change.
  ListValue(List<Value> items) : items = List.unmodifiable(items);

  final List<Value> items;

  @override
  bool operator ==(Object other) =>
      other is ListValue && itemsEqual(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}

/// Values under keys.
final class RecordValue extends Value {
  /// A copy of [entries] that no one can change.
  RecordValue(Map<RecordKey, Value> entries)
    : entries = Map.unmodifiable(entries);

  final Map<RecordKey, Value> entries;

  @override
  bool operator ==(Object other) =>
      other is RecordValue && entriesEqual(other.entries, entries);

  @override
  int get hashCode => entriesHash(entries);
}
