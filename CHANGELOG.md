# Changelog

## 0.4.0

Breaking.

- `Text`, `ParameterName` and `RecordKey` refuse a lone surrogate or a
  noncharacter, by checked_json's `isInterchangeText`. checked_json never
  hands such text over from JSON, so only a value built in Dart changes: it
  was built and then threw when written, and now `parse` gives null and the
  constructor throws an `ArgumentError`.
- `ParameterName.limits` and `RecordKey.limits` are now `.rules`, and
  `Text.rules` is new; each names every rule the type keeps, and refusals
  use it: `parse` and `Value.fromJson` refuse text with
  `text ${Text.rules}, at: …` where they said `text is over 16384 code
  points, at: …`.
- `TreeSize` is no longer exported. Nothing outside this package used it.
- checked_json ^0.7.5.

## 0.3.0

Breaking.

- `If(condition: …, then: …, otherwise: …)`, written
  `{"if": {"condition": …, "then": …, "otherwise": …}}`, all three
  required and no others. It is one node over its three operands. A new
  case of the sealed `Expression`, so a switch over every kind of
  expression must name it.
- `parseDecoded` and `Value.fromJson` take checked_json's sealed `JsonValue`
  in place of `Object?`, so only a value checked_json has already checked
  reaches them, and their readers name every kind of JSON value. A caller
  holding plain decoded JSON passes `JsonValue.parse(json)`; one holding a
  field of a checked_json object passes `object.value('field')`.
- checked_json ^0.7.2. Before this package sees any JSON, checked_json now
  refuses more than `jsonValueCountLimit` values in all (so a Dart value
  that holds one list at many places can't make `JsonValue.parse` copy
  without end), a lone surrogate or noncharacter in any string, and a whole
  number from 2^53 up to 1e21 in size. Such input is refused in
  checked_json's words, before this package's own limits.
- `toJson` writes every object's keys sorted (RFC 8785's order), so one
  expression has one spelling: `{"endsWith":{"suffix":…,"text":…}}`.
- `ParameterName` and `RecordKey` print as the text they hold.
- A `ParameterName` is 1 to 30 grapheme clusters and a `RecordKey` 1 to 64,
  where both counted code points: a name made of letters with combining
  accents, or of emoji joined into one, now fits what a person sees as 30
  characters. Each also has a ceiling in code points, checked first: 120
  (`ParameterName.maxCodePoints`) and 256 (`RecordKey.maxCodePoints`).
  `maxLength` on both is now `maxGraphemeClusters`. Refusals name both
  limits (`ParameterName.limits`, `RecordKey.limits`). Clusters are UAX #29's
  under Unicode 18.0.0, from `is_unicode_text` ^0.1.1, which needs Dart
  ^3.14.0.

## 0.2.1

- `TreeSize`, exported: a tree's nodes, levels and code points, worked out
  from its parts' sizes without building it. `TreeSize.of`, `.text`,
  `.wholeNumber`, `.boolean`, `.parentOf` and `.parentOfCopies` make one;
  `limitPassed` names the `BoundedTree` limit it passes, in the words a
  refusal uses. Counts stop at `TreeSize.ceiling` (2^50).
- `RecordKey.codePointCount`: the code points a key adds to its record.

## 0.2.0

- checked_json ^0.6.0. `parse` now refuses number text written as a
  fraction whose double is whole (`2.0000000000000001`, `9007199254740990.6`,
  `1e-400`), which 0.1.0 read as a whole number, and a number too large for a
  double (`1e400`). A web build refuses a whole number at or past 2^53, as
  the VM does.

- `ParameterName.maxLength` (30). A name's limit is counted in code points,
  which its docs and refusals now say, in place of "characters".
- The README says how text is measured: this package's limits count code
  points, while TEL compares grapheme clusters in NFC and lowers per code
  point, both under Unicode 18.0.0.

- Size limits, each held by its type so a value or expression past one
  can't be built; `parse` and `Value.fromJson` refuse one at its JSON
  Pointer:
  - `Text` is at most 16,384 code points (`Text.maxLength`), so at most
    64 KiB of UTF-8. `Text.parse` gives null past it; `Text(…)` throws an
    `ArgumentError` and is no longer `const`.
  - `ListValue` holds at most 100 items and `RecordValue` 100 entries, as
    `ListOf` and `RecordOf` do (`ListValue.maxItems`,
    `RecordValue.maxEntries`), with `withItems` and `withEntries` giving
    null past them.
  - Every tree is at most 10,000 nodes, 32 levels and 1,048,576 code points
    of text, counting record keys and parameter names
    (`BoundedTree.maxNodes`, `BoundedTree.maxDepth`,
    `BoundedTree.maxCodePoints`). `Value` and `Expression` implement
    `BoundedTree`, so each has a `nodeCount`, `depth` and `codePointCount`.
    `Lower.withText` and `EndsWith.withOperands` give null past a limit;
    `Lower(…)` and `EndsWith(…)` throw and are no longer `const`. A refusal
    names the limit that was passed.
  - Depth is refused on the way down, so input nested far past 32 levels
    is a `FormatException`, never a stack overflow.

## 0.1.0

- TEL's stage-1 expressions, moved from tool_expression_language: `Value`
  (`Text`, `Boolean`), the sealed `Expression` (`Literal`, `Lower`,
  `EndsWith`), and `parse` and `parseDecoded`.
- Values and expressions compare by what they hold: two trees built the same
  way are `==` and share a `hashCode`.
- Every keyed expression holds an object of named operands, even with one
  operand: `{"lower": {"text": …}}`, and `Lower` takes `text:`.
- `ParameterReference`, written `{"parameterReference": {"parameter": "<name>"}}`:
  a reference to a parameter the tool declares. `ParameterName` is 1 to 30
  characters.
- `ListOf`, written `{"listOf": {"items": [...]}}`: a list of up to 100
  expressions (`ListOf.maxItems`), possibly empty. It works out to a
  `ListValue`. Both copy their items, so changing the list passed in changes
  neither.
- `RecordOf`, written `{"recordOf": {"entries": {"<key>": <expression>, …}}}`:
  up to 100 expressions (`RecordOf.maxEntries`) under keys, possibly none.
  It works out to a `RecordValue`. A `RecordKey` is 1 to 64 code points.
  Records compare by their entries in any order, and copy their entries.
  A refusal inside one names the key, escaped as JSON Pointer requires.
- `WholeNumber`, written as a bare JSON number: a whole number from
  -(2^53 - 1) to 2^53 - 1 (`WholeNumber.max`). `3.0` reads as `3`, as
  checked_json reads one; a fraction such as `2.5` is refused.
- `toJson` on every `Expression`, the decoded JSON `parseDecoded` reads back
  as an equal expression.
- A `Literal` holds a `LiteralValue`: `Text`, `Boolean` or `WholeNumber`, the
  values written bare in JSON. A list or record is written with `listOf` or
  `recordOf`, so a `Literal` can no longer hold a `ListValue` or
  `RecordValue`.
- `Value.toJson` and `Value.fromJson`, a value's JSON: a string, boolean,
  whole number, array or object. `fromJson` reads data, never an expression,
  so `{"lower": …}` is a record. It refuses null, a fraction, and a key that
  isn't a `RecordKey`, naming where as a JSON Pointer.
