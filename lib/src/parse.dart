import 'package:checked_json/checked_json.dart';

import 'expression.dart';
import 'parameter_name.dart';
import 'record_key.dart';
import 'value.dart';

/// The expression the JSON text [json] spells.
///
/// A [FormatException] when [json] isn't JSON, names a key twice in one
/// object, or isn't an expression; a refusal of the expression says where
/// in the tree it is, as a JSON Pointer.
Expression parse(String json) =>
    parseDecoded(decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(json));

/// The expression [value] spells, where [value] was decoded from JSON
/// already, such as an expression inside a larger document checked_json read.
///
/// Give text to [parse] instead: once a map exists, a key that was
/// written twice is already lost.
Expression parseDecoded(Object? value) => _parse(value, '');

Expression _parse(Object? json, String at) => switch (json) {
  String s => Literal(Text(s)),
  bool b => Literal(Boolean(b)),
  num n => Literal(_parseWholeNumber(n, at)),
  _ => switch (JsonObject.parse(json)) {
    final o? => _parseKeyedExpression(o, at),
    null => throw FormatException('TEL found invalid JSON at: $at'),
  },
};

/// [n] as a [WholeNumber]: `3`, or `3.0` as checked_json's [wholeNumber]
/// reads one, but never `3.5`, and never past ±[WholeNumber.max].
WholeNumber _parseWholeNumber(num n, String at) =>
    switch (wholeNumber(n)) {
      final i? => WholeNumber.parse(i),
      null => null,
    } ??
    (throw FormatException(
      'a number must be whole and at most ±${WholeNumber.max}, at: $at',
    ));

Expression _parseKeyedExpression(JsonObject o, [String at = '']) =>
    switch (o.keys.toList()) {
      ['lower'] => _parseLower(o, '$at/lower'),
      ['endsWith'] => _parseEndsWith(o, '$at/endsWith'),
      ['parameterReference'] => _parseParameterReference(
        o,
        '$at/parameterReference',
      ),
      ['listOf'] => _parseListOf(o, '$at/listOf'),
      ['recordOf'] => _parseRecordOf(o, '$at/recordOf'),
      _ => throw FormatException('No valid operation found, at: $at'),
    };

Lower _parseLower(JsonObject o, [String at = '']) {
  final operandObject = JsonObject.parse(o['lower']);

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "Lower takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  return Lower(text: _parse(operandObject['text'], '$at/text'));
}

EndsWith _parseEndsWith(JsonObject o, [String at = '']) {
  final operandsObject = JsonObject.parse(o['endsWith']);

  if (operandsObject is! JsonObject || operandsObject.length != 2) {
    throw FormatException(
      "EndsWith takes a JSON object with 2 key/value pairs, at: $at",
    );
  }

  return EndsWith(
    text: _parse(operandsObject['text'], '$at/text'),
    suffix: _parse(operandsObject['suffix'], '$at/suffix'),
  );
}

ParameterReference _parseParameterReference(JsonObject o, [String at = '']) {
  final operandObject = JsonObject.parse(o['parameterReference']);

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "ParameterReference takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final parameterNameString = operandObject['parameter'];

  if (parameterNameString is! String) {
    throw FormatException("Parameter name must be a String, at: $at/parameter");
  }

  final parameterName = ParameterName.parse(parameterNameString);

  if (parameterName == null) {
    throw FormatException(
      'parameter is not a valid name (1 to 30 characters), at: $at/parameter',
    );
  }

  return ParameterReference(parameter: parameterName);
}

ListOf _parseListOf(JsonObject o, [String at = '']) {
  final operandObject = JsonObject.parse(o['listOf']);

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "ListOf takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final items = operandObject['items'];

  if (items is! List<Object?>) {
    throw FormatException("items must be a JSON array, at: $at/items");
  }

  if (items.length > ListOf.maxItems) {
    throw FormatException(
      'items holds more than ${ListOf.maxItems}, at: $at/items',
    );
  }

  return ListOf(
    items: [
      for (var i = 0; i < items.length; i++) _parse(items[i], '$at/items/$i'),
    ],
  );
}

RecordOf _parseRecordOf(JsonObject o, [String at = '']) {
  final operandObject = JsonObject.parse(o['recordOf']);

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "RecordOf takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final entriesObject = JsonObject.parse(operandObject['entries']);

  if (entriesObject is! JsonObject) {
    throw FormatException("entries must be a JSON object, at: $at/entries");
  }

  if (entriesObject.length > RecordOf.maxEntries) {
    throw FormatException(
      'entries holds more than ${RecordOf.maxEntries}, at: $at/entries',
    );
  }

  return RecordOf(
    entries: {
      for (final MapEntry(:key, :value) in entriesObject.entries)
        _parseRecordKey(key, '$at/entries/${_pointerToken(key)}'): _parse(
          value,
          '$at/entries/${_pointerToken(key)}',
        ),
    },
  );
}

RecordKey _parseRecordKey(String key, String at) =>
    RecordKey.parse(key) ??
    (throw FormatException(
      'key is not 1 to ${RecordKey.maxLength} code points, at: $at',
    ));

/// [key] as one JSON Pointer reference token: `~` becomes `~0`, then `/`
/// becomes `~1`.
String _pointerToken(String key) =>
    key.replaceAll('~', '~0').replaceAll('/', '~1');
