import 'package:checked_json/checked_json.dart';

import 'bounded_tree.dart';
import 'json_pointer.dart';
import 'record_key.dart';
import 'value.dart';

/// The value the decoded JSON [json] holds, refused with a [FormatException]
/// naming its JSON Pointer under [at].
Value readValue(Object? json, String at) =>
    _readValue(json, at, BoundedTree.maxDepth);

Value _readValue(Object? json, String at, int levelsLeft) {
  refuseIfTooDeep(levelsLeft, at);
  return switch (json) {
    String s => readText(s, at),
    bool b => Boolean(b),
    num n => readWholeNumber(n, at),
    List<Object?> items when items.length > ListValue.maxItems =>
      throw FormatException(
        'array holds more than ${ListValue.maxItems}, at: $at',
      ),
    List<Object?> items => _readList(items, at, levelsLeft - 1),
    _ => switch (JsonObject.parse(json)) {
      final o? when o.length > RecordValue.maxEntries => throw FormatException(
        'object holds more than ${RecordValue.maxEntries}, at: $at',
      ),
      final o? => _readRecord(o, at, levelsLeft - 1),
      null => throw FormatException('not a value, at: $at'),
    },
  };
}

ListValue _readList(List<Object?> items, String at, int levelsLeft) {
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
  for (final MapEntry(:key, :value) in o.entries) {
    final where = '$at/${pointerToken(key)}';
    read[readRecordKey(key, where)] = _readValue(value, where, levelsLeft);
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
