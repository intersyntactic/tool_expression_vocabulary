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
Expression parse(String json) => parseDecoded(JsonValue.decode(json));

/// The expression [value] spells, where [value] was decoded already, such as
/// an expression inside a larger document checked_json read.
///
/// Give text to [parse] instead: once a map exists, a key that was
/// written twice is already lost, and a fraction whose double is whole
/// already reads as that whole number. The limits refuse as they do in
/// [parse].
Expression parseDecoded(JsonValue value) =>
    _parse(value, '', BoundedTree.maxDepth);

/// The expression [json] spells at [at], with [levelsLeft] levels of
/// [BoundedTree.maxDepth] still free for it and everything under it. A null
/// [json] is an operand that is absent.
Expression _parse(JsonValue? json, String at, int levelsLeft) {
  refuseIfTooDeep(levelsLeft, at);
  return switch (json) {
    JsonString(:final value) => Literal(readText(value, at)),
    JsonBoolean(:final value) => Literal(Boolean(value)),
    JsonNumber(:final value) => Literal(readWholeNumber(value, at)),
    JsonObject o => _parseKeyedExpression(o, at, levelsLeft - 1),
    JsonList() ||
    JsonNull() ||
    null => throw FormatException('TEL found invalid JSON at: $at'),
  };
}

/// The keyed expression [o] at [at], whose operands have [levelsLeft]
/// levels free.
Expression _parseKeyedExpression(JsonObject o, String at, int levelsLeft) =>
    switch (o.keys.toList()) {
      ['lower'] => _parseLower(o, '$at/lower', levelsLeft),
      ['endsWith'] => _parseEndsWith(o, '$at/endsWith', levelsLeft),
      ['if'] => _parseIf(o, '$at/if', levelsLeft),
      ['parameterReference'] => _parseParameterReference(
        o,
        '$at/parameterReference',
      ),
      ['listOf'] => _parseListOf(o, '$at/listOf', levelsLeft),
      ['recordOf'] => _parseRecordOf(o, '$at/recordOf', levelsLeft),
      _ => throw FormatException('No valid operation found, at: $at'),
    };

Lower _parseLower(JsonObject o, String at, int levelsLeft) {
  final operandObject = o.value('lower');

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "Lower takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final text = _parse(
    operandObject.valueOrNull('text'),
    '$at/text',
    levelsLeft,
  );
  return Lower.withText(text) ?? (throw overTreeLimitsAt(at, [text]));
}

If _parseIf(JsonObject o, String at, int levelsLeft) {
  final operandsObject = o.value('if');

  if (operandsObject is! JsonObject || operandsObject.length != 3) {
    throw FormatException(
      "If takes a JSON object with 3 key/value pairs, at: $at",
    );
  }

  final condition = _parse(
    operandsObject.valueOrNull('condition'),
    '$at/condition',
    levelsLeft,
  );
  final then = _parse(
    operandsObject.valueOrNull('then'),
    '$at/then',
    levelsLeft,
  );
  final otherwise = _parse(
    operandsObject.valueOrNull('otherwise'),
    '$at/otherwise',
    levelsLeft,
  );
  return If.withOperands(
        condition: condition,
        then: then,
        otherwise: otherwise,
      ) ??
      (throw overTreeLimitsAt(at, [condition, then, otherwise]));
}

EndsWith _parseEndsWith(JsonObject o, String at, int levelsLeft) {
  final operandsObject = o.value('endsWith');

  if (operandsObject is! JsonObject || operandsObject.length != 2) {
    throw FormatException(
      "EndsWith takes a JSON object with 2 key/value pairs, at: $at",
    );
  }

  final text = _parse(
    operandsObject.valueOrNull('text'),
    '$at/text',
    levelsLeft,
  );
  final suffix = _parse(
    operandsObject.valueOrNull('suffix'),
    '$at/suffix',
    levelsLeft,
  );
  return EndsWith.withOperands(text: text, suffix: suffix) ??
      (throw overTreeLimitsAt(at, [text, suffix]));
}

ParameterReference _parseParameterReference(JsonObject o, String at) {
  final operandObject = o.value('parameterReference');

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "ParameterReference takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final parameterNameString = operandObject.valueOrNull('parameter');

  if (parameterNameString is! JsonString) {
    throw FormatException("Parameter name must be a String, at: $at/parameter");
  }

  final parameterName = ParameterName.parse(parameterNameString.value);

  if (parameterName == null) {
    throw FormatException(
      'parameter ${ParameterName.limits}, at: $at/parameter',
    );
  }

  return ParameterReference(parameter: parameterName);
}

ListOf _parseListOf(JsonObject o, String at, int levelsLeft) {
  final operandObject = o.value('listOf');

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "ListOf takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final items = operandObject.valueOrNull('items');

  if (items is! JsonList) {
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
  final operandObject = o.value('recordOf');

  if (operandObject is! JsonObject || operandObject.length != 1) {
    throw FormatException(
      "RecordOf takes a JSON object with 1 key/value pair, at: $at",
    );
  }

  final entriesObject = operandObject.valueOrNull('entries');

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
  for (final (:key, :value, where: _) in entriesObject.decodedFields(
    (v) => v,
  )) {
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
