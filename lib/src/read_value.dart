import 'package:checked_json/checked_json.dart';

import 'json_pointer.dart';
import 'record_key.dart';
import 'value.dart';

/// The value the decoded JSON [json] holds, refused with a [FormatException]
/// naming its JSON Pointer under [at].
Value readValue(Object? json, String at) => switch (json) {
  String s => Text(s),
  bool b => Boolean(b),
  num n => readWholeNumber(n, at),
  List<Object?> items => ListValue([
    for (var i = 0; i < items.length; i++) readValue(items[i], '$at/$i'),
  ]),
  _ => switch (JsonObject.parse(json)) {
    final o? => RecordValue({
      for (final MapEntry(:key, :value) in o.entries)
        readRecordKey(key, '$at/${pointerToken(key)}'): readValue(
          value,
          '$at/${pointerToken(key)}',
        ),
    }),
    null => throw FormatException('not a value, at: $at'),
  },
};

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
