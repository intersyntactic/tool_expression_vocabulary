import 'package:checked_json/checked_json.dart';

import 'expression.dart';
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
  _ => switch (JsonObject.parse(json)) {
    final o? => _parseOperation(o, at),
    null => throw FormatException('TEL found invalid JSON at: $at'),
  },
};

Expression _parseOperation(JsonObject o, [String at = '']) =>
    switch (o.keys.toList()) {
      ['lower'] => Lower(_parse(o['lower'], '$at/lower')),
      ['endsWith'] => _parseEndsWith(o, at: '$at/endsWith'),
      _ => throw FormatException('No valid operation found, at: $at'),
    };

EndsWith _parseEndsWith(JsonObject o, {String at = ''}) {
  final paramsObject = JsonObject.parse(o['endsWith']);

  if (paramsObject is! JsonObject || paramsObject.length != 2) {
    throw FormatException(
      "EndsWith takes a JSON object with 2 key/value pairs, at: $at",
    );
  }

  return EndsWith(
    text: _parse(paramsObject['text'], '$at/text'),
    suffix: _parse(paramsObject['suffix'], '$at/suffix'),
  );
}
