import 'package:checked_json/checked_json.dart';

import 'bounded_tree.dart';
import 'expression.dart';
import 'json_pointer.dart';
import 'parameter_name.dart';
import 'read_value.dart';
import 'record_key.dart';
import 'value.dart';

/// The expression the JSON text [json] spells.
///
/// A [FormatException] when [json] isn't JSON, names a key twice in one
/// object, isn't an expression, or passes a limit: text over
/// [Text.maxLength] code points, a list or record over its cap, or a tree
/// past [BoundedTree]'s limits. A refusal of the expression says where in
/// the tree it is, as a JSON Pointer.
Expression parse(String json) =>
    parseDecoded(decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(json));

/// The expression [value] spells, where [value] was decoded from JSON
/// already, such as an expression inside a larger document checked_json read.
///
/// Give text to [parse] instead: once a map exists, a key that was
/// written twice is already lost, and a fraction whose double is whole
/// already reads as that whole number. The limits refuse as they do in
/// [parse].
Expression parseDecoded(Object? value) =>
    _parse(value, '', BoundedTree.maxDepth);

/// The expression [json] spells at [at], with [levelsLeft] levels of
/// [BoundedTree.maxDepth] still free for it and everything under it.
Expression _parse(Object? json, String at, int levelsLeft) {
  refuseIfTooDeep(levelsLeft, at);
  return switch (json) {
    String s => Literal(readText(s, at)),
    bool b => Literal(Boolean(b)),
    num n => Literal(readWholeNumber(n, at)),
    _ => switch (JsonObject.parse(json)) {
      final o? => _parseKeyedExpression(o, at, levelsLeft - 1),
      null => throw FormatException('TEL found invalid JSON at: $at'),
    },
  };
}

/// The keyed expression [o] at [at], whose operands have [levelsLeft]
/// levels free.
Expression _parseKeyedExpression(JsonObject o, String at, int levelsLeft) =>
    switch (o.keys.toList()) {
      ['lower'] => _parseLower(o, '$at/lower', levelsLeft),
      ['endsWith'] => _parseEndsWith(o, '$at/endsWith', levelsLeft),
      ['parameterReference'] => _parseParameterReference(
        o,
        '$at/parameterReference',
      ),
      ['listOf'] => _parseListOf(o, '$at/listOf', levelsLeft),
      ['recordOf'] => _parseRecordOf(o, '$at/recordOf', levelsLeft),
      _ => throw FormatException('No valid operation found, at: $at'),
    };

Lower _parseLower(JsonObject o, String at, int levelsLeft) {
  final operandObject = JsonObject.parse(o['lower']);

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "Lower takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final text = _parse(operandObject['text'], '$at/text', levelsLeft);
  return Lower.withText(text) ?? (throw overTreeLimitsAt(at, [text]));
}

EndsWith _parseEndsWith(JsonObject o, String at, int levelsLeft) {
  final operandsObject = JsonObject.parse(o['endsWith']);

  if (operandsObject is! JsonObject || operandsObject.length != 2) {
    throw FormatException(
      "EndsWith takes a JSON object with 2 key/value pairs, at: $at",
    );
  }

  final text = _parse(operandsObject['text'], '$at/text', levelsLeft);
  final suffix = _parse(operandsObject['suffix'], '$at/suffix', levelsLeft);
  return EndsWith.withOperands(text: text, suffix: suffix) ??
      (throw overTreeLimitsAt(at, [text, suffix]));
}

ParameterReference _parseParameterReference(JsonObject o, String at) {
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
      'parameter is not 1 to ${ParameterName.maxLength} code points, '
      'at: $at/parameter',
    );
  }

  return ParameterReference(parameter: parameterName);
}

ListOf _parseListOf(JsonObject o, String at, int levelsLeft) {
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

  final parsed = <Expression>[];
  for (var i = 0; i < items.length; i++) {
    parsed.add(_parse(items[i], '$at/items/$i', levelsLeft));
    refuseIfOverTreeLimits(at, parsed);
  }
  return ListOf.withItems(parsed) ?? (throw overTreeLimitsAt(at, parsed));
}

RecordOf _parseRecordOf(JsonObject o, String at, int levelsLeft) {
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

  final parsed = <RecordKey, Expression>{};
  var keyCodePoints = 0;
  for (final MapEntry(:key, :value) in entriesObject.entries) {
    final where = '$at/entries/${pointerToken(key)}';
    parsed[readRecordKey(key, where)] = _parse(value, where, levelsLeft);
    keyCodePoints += key.runes.length;
    refuseIfOverTreeLimits(at, parsed.values, ownCodePoints: keyCodePoints);
  }
  return RecordOf.withEntries(parsed) ??
      (throw overTreeLimitsAt(
        at,
        parsed.values,
        ownCodePoints: codePointsOfKeys(entriesObject.keys),
      ));
}
