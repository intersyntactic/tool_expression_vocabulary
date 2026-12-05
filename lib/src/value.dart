import 'entries_equal.dart';
import 'items_equal.dart';
import 'record_key.dart';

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
