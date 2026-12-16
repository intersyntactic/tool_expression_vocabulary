import 'package:checked_json/checked_json.dart';

import 'bounded_tree.dart';
import 'json_pointer.dart';
import 'record_key.dart';
import 'value.dart';

/// The value [json] holds, refused with a [FormatException] naming its JSON
/// Pointer under [at].
Value readValue(JsonValue json, String at) =>
    _readValue(json, at, BoundedTree.maxDepth);

Value _readValue(JsonValue json, String at, int levelsLeft) {
  refuseIfTooDeep(levelsLeft, at);
  return switch (json) {
    JsonString(:final value) => readText(value, at),
    JsonBoolean(:final value) => Boolean(value),
    JsonNumber(:final value) => readWholeNumber(value, at),
    JsonList items when items.length > ListValue.maxItems =>
      throw FormatException(
        'array holds more than ${ListValue.maxItems}, at: $at',
      ),
    JsonList items => _readList(items, at, levelsLeft - 1),
    JsonObject o when o.length > RecordValue.maxEntries =>
      throw FormatException(
        'object holds more than ${RecordValue.maxEntries}, at: $at',
      ),
    JsonObject o => _readRecord(o, at, levelsLeft - 1),
    JsonNull() => throw FormatException('not a value, at: $at'),
  };
}

ListValue _readList(JsonList items, String at, int levelsLeft) {
  final read = <Value>[];
  for (var i = 0; i < items.length; i++) {
    read.add(_readValue(items[i], '$at/$i', levelsLeft));
    refuseIfOverTreeLimits(at, read);
  }
  return ListValue.withItems(read) ?? (throw overTreeLimitsAt(at, read));
}

RecordValue _readRecord(JsonObject o, String at, int levelsLeft) {
  final read = <RecordKey, Value>{};
  var keyCodePoints = 0;
  for (final key in o.keys) {
    final where = '$at/${pointerToken(key)}';
    read[readRecordKey(key, where)] = _readValue(
      o.value(key),
      where,
      levelsLeft,
    );
    keyCodePoints += key.runes.length;
    refuseIfOverTreeLimits(at, read.values, ownCodePoints: keyCodePoints);
  }
  return RecordValue.withEntries(read) ??
      (throw overTreeLimitsAt(
        at,
        read.values,
        ownCodePoints: codePointsOfKeys(o.keys),
      ));
}

/// [text] as a [Text], refused when it is over [Text.maxLength] code points.
Text readText(String text, String at) =>
    Text.parse(text) ??
    (throw FormatException(
      'text is over ${Text.maxLength} code points, at: $at',
    ));

/// [n] as a [WholeNumber]: `3`, or `3.0` as checked_json's [wholeNumber]
/// reads one, but never `3.5`, and never past ±[WholeNumber.max].
WholeNumber readWholeNumber(num n, String at) =>
    switch (wholeNumber(n)) {
      final i? => WholeNumber.parse(i),
      null => null,
    } ??
    (throw FormatException(
      'a number must be whole and at most ±${WholeNumber.max}, at: $at',
    ));

/// [key] as a [RecordKey], refused when it is not 1 to
/// [RecordKey.maxLength] code points.
RecordKey readRecordKey(String key, String at) =>
    RecordKey.parse(key) ??
    (throw FormatException(
      'key is not 1 to ${RecordKey.maxLength} code points, at: $at',
    ));
