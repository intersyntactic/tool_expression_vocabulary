# is_tool_expression_vocabulary

The expressions of TEL, the tool expression language, and their JSON form.
This package says what an expression is and how one is read; it does not
evaluate one. Evaluation lives in
[tool_expression_language](https://github.com/intersyntactic/tool_expression_language),
which depends on this package.

It is a vocabulary because no one program owns it: TEL evaluates
expressions, `is_tool_definition_vocabulary` writes them inside tool
definitions, and an agent loop reaches them through TEL. So it depends on
nothing but `checked_json`.

## JSON means text

Here "JSON" is the text, never the decoded maps and lists. `parse` takes a
`String` of JSON; `parseDecoded` takes a checked_json `JsonValue` something
else already decoded, such as an expression inside a larger document
(`document.value('when')`). `Value.fromJson` takes a `JsonValue` too.

`toJson` writes an expression back as plain decoded JSON, which
`JsonValue.parse` turns into the `JsonValue` that `parseDecoded` reads:
`parseDecoded(JsonValue.parse(e.toJson())) == e` for every expression. A program that
writes expressions inside its own documents calls it, so this package is the
only writer of the format as well as its only reader.

A `Value` has a JSON form too, for carrying one between programs, such as
the arguments a model sent or what an expression worked out to:
`Value.fromJson` and `toJson`. It is plain data: a string, boolean, whole
number, array or object. The same object means different things to the two
readers. `{"lower": {"text": "A"}}` read with `parseDecoded` is the
operation `lower`, and read with `Value.fromJson` is a record with one entry
named `lower`.

## How an expression is written

A JSON string, boolean or whole number on its own is a literal: `"report.pdf"`,
`true`, `3`. A whole number is at most ±9007199254740991 (2^53 - 1,
`WholeNumber.max`), the largest every platform holds exactly. `3.0` is read as
`3`, and a fraction such as `2.5` is refused.

Every other expression is a keyed expression: an object with exactly one
key, and the key says which kind of expression it is.

Under the key is always an object of named operands, even when there is
only one. The names say which operand is which, so they can be written in
any order, and every kind of expression has the same shape. `toJson` writes
every object's keys sorted (RFC 8785's order, from checked_json), so one
expression always has one spelling:

```json
{"lower": {"text": "REPORT.PDF"}}
{"lower": {"text": {"lower": {"text": "Report.PDF"}}}}
{"endsWith": {"text": "report.pdf", "suffix": ".pdf"}}
{"endsWith": {"suffix": ".pdf", "text": "report.pdf"}}
{"if": {"condition": {"endsWith": {"text": "report.pdf", "suffix": ".pdf"}}, "then": "PDF", "otherwise": "other"}}
{"listOf": {"items": ["report", {"lower": {"text": "Q4"}}]}}
{"recordOf": {"entries": {"name": "report", "draft": true}}}
```

A bare JSON array is not an expression: a list is written with `listOf`,
whose `items` are expressions. It holds at most 100 of them
(`ListOf.maxItems`), and may be empty.

A JSON object is a keyed expression, not a record: a record is written with
`recordOf`, whose `entries` are an object of expressions under keys. It
holds at most 100 entries (`RecordOf.maxEntries`), and may be empty. Each
key is 1 to 64 grapheme clusters (`RecordKey.maxGraphemeClusters`) and at
most 256 code points (`RecordKey.maxCodePoints`). The order of entries does not
matter: two records with the same entries are equal.

The key is the Dart class's name and each operand's name is the Dart
field's, both starting lower-case: `{"endsWith": {"text": …, "suffix": …}}`
reads back as `EndsWith(text: …, suffix: …)`.

Every new kind of expression follows these rules, so a reader who knows one
kind can read them all.

## Operands, parameters and arguments

These three words mean different things here, and each means only one:

- An **operand** is what an expression works on: `endsWith`'s `text` and
  `suffix`, `lower`'s `text`, or `if`'s `condition`, `then` and `otherwise`
  (not `else`, a Dart keyword). Which branch an `if` gives, and that its
  condition must be a boolean, is for TEL's `evaluate`; this package only
  says the shape.
- A **parameter** is what a tool declares it takes, such as `number` on a
  tool that closes an issue. An expression refers to one by name:
  `{"parameterReference": {"parameter": "number"}}`. A parameter's name is
  1 to 30 grapheme clusters (`ParameterName.maxGraphemeClusters`) and at
  most 120 code points (`ParameterName.maxCodePoints`).
- An **argument** is the value a call supplies for a parameter, such as `42`.
  Arguments never appear in an expression: filling a tool's template
  replaces each parameter reference with its argument, outside this package.

## How text is measured

Each unit has one job: a name's length counts grapheme clusters, a size
limit counts code points, comparisons count grapheme clusters, and a budget
for what goes over the wire counts UTF-8 bytes. Each limit or operation
says which it uses, and never says "characters".

- **A name's length counts grapheme clusters**, the characters a person
  sees, because "up to 30 characters" is a promise to the person writing
  one: a `ParameterName` is 1 to 30, a `RecordKey` 1 to 64. Clusters are
  found by UAX #29's default rules under Unicode 18.0.0
  (`is_unicode_text`), so whether a name is valid depends on that version.
  One cluster can hold any number of code points, so each name also has a
  ceiling in code points, checked first: 120 for a `ParameterName`
  (`maxCodePoints`), 256 for a `RecordKey`.
- **This package's size limits count code points**: a `Text` is at most
  16,384 (`Text.maxLength`), and a tree's text at most 1,048,576. A
  code point is one Unicode number, so `é` written as one precomposed
  character is 1, and `é` written as `e` plus a combining accent is 2. The
  count is cheap and the same under every Unicode version. A code point is
  at most 4 bytes in UTF-8, so a text is at most 64 KiB.
- **TEL's comparisons work on grapheme clusters**: what a reader sees as
  one character, such as `é` however it is written, or a flag emoji built
  from two code points. `endsWith` puts both sides in Unicode Normalization
  Form C (NFC), then compares whole clusters, under the default rules of
  Unicode Standard Annex 29 in **Unicode 18.0.0**. Values themselves are
  never normalized; only the comparison is.
- **TEL's `lower` works per code point**, because case mapping is defined
  per code point: each one maps through TEL's own one-to-one table, Unicode
  18.0.0's simple lowercase, without normalizing, so a decomposed `é` lowers
  to a decomposed `é`. The special cases that change a character's length
  or depend on its neighbours (`İ` → `i` followed by U+0307 COMBINING DOT
  ABOVE, a final `Σ` → `ς`) are not used: `İ` lowers to `i`, and every `Σ`
  to `σ`.

The Unicode version is part of what an expression means. Where characters
split into clusters, and what a character lowers to, can change between
Unicode versions (18.0.0 changed one clustering rule, GB9c), so the same
expression could give a different answer under another version. TEL fixes
the version with its own tables, generated from the 18.0.0 data, rather than
taking whatever version a library ships.

## How big a tree can grow

Every value and expression is a tree, and none can be built past three
limits (`BoundedTree.maxNodes`, `BoundedTree.maxDepth` and
`BoundedTree.maxCodePoints`):

- **10,000 nodes**, counting the root. Each value or expression is one node:
  `ListValue([Text('a'), ListValue([])])` is 3. A `Literal` is one node; the
  value written in it is not counted again.
- **32 levels**, a node with no children being 1. Each expression is one
  level, though its JSON nests two: `{"lower": {"text": "A"}}` is 2 levels,
  the `lower` and its `"A"`.
- **1,048,576 code points of text** (1 Mi, at most 4 MiB of UTF-8), counting
  every text, record key and parameter name in the tree. Without it, 10,000
  nodes of 16,384 code points each could make one tree of hundreds of
  megabytes.

A refusal names the limit that was passed: "nests deeper than 32 levels",
"holds more than 10000 nodes", or "holds more than 1048576 code points of
text".

These limits are checked after checked_json has read the JSON, which refuses
more than `jsonValueCountLimit` values in all, wherever they sit. That
checked_json limit comes first, so JSON far past 10,000 nodes may be refused
in checked_json's words rather than these.

A `ListValue` holds at most 100 items and a `RecordValue` 100 entries, as
`ListOf` and `RecordOf` do. Each node counts its own size when it is built,
so a filled template, built from values that each keep to the limits, still
can't pass them: the list that would is refused when it is built.
`parse` and `Value.fromJson` refuse a tree past a limit at the node that
passes it. Depth is refused on the way down, so reading input nested far
deeper than 32 levels is a refusal, never a stack overflow.

To check a tree against the limits before building it, as a schema for
values does, work out its `TreeSize` from the sizes of its parts:
`TreeSize.text(n)`, `TreeSize.wholeNumber` and `TreeSize.boolean` for
leaves, `TreeSize.parentOf` for a list or record over listed parts (a
record's own code points are its keys', `RecordKey.codePointCount`), and
`TreeSize.parentOfCopies` for up to n copies of one part without listing
them. A size can be past the limits; its `limitPassed` names the limit in
the words a refusal uses, or is null. Each count stops at `TreeSize.ceiling`
(2^50), so copies nested many levels deep never overflow.

## Refusals

`parse` refuses anything that is not an expression with a
`FormatException`, and names where in the tree it happened as a JSON
Pointer, such as `/endsWith/text/lower/text`. A record key in a location is
escaped as JSON Pointer requires: `~` becomes `~0` and `/` becomes `~1`, so
the entry under `a/b` is at `/recordOf/entries/a~1b`.
