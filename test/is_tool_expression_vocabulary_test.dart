import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:test/test.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart';

void main() {
  group('stage 1: parse', () {
    test('reads the same expression from decoded JSON', () {
      final expression = expressionOf({
        'endsWith': {
          'text': {
            'lower': {'text': 'REPORT.DOCX'},
          },
          'suffix': '.docx',
        },
      });

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(text: Literal(Text('REPORT.DOCX'))),
            suffix: Literal(Text('.docx')),
          ),
        ),
      );
    });

    test('reads named operands in either order', () {
      final expression = parse(
        '{"endsWith": {"suffix": ".docx", "text": {"lower": {"text": "REPORT.DOCX"}}}}',
      );

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(text: Literal(Text('REPORT.DOCX'))),
            suffix: Literal(Text('.docx')),
          ),
        ),
      );
    });

    test('reads JSON text', () {
      final expression = parse(
        '{"endsWith": {"text": {"lower": {"text": "REPORT.DOCX"}}, "suffix": ".docx"}}',
      );

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(text: Literal(Text('REPORT.DOCX'))),
            suffix: Literal(Text('.docx')),
          ),
        ),
      );
    });

    test('a bare string is text, and true is a boolean', () {
      expect(parse('"hi"'), equals(Literal(Text('hi'))));
      expect(parse('true'), equals(Literal(Boolean(true))));
    });

    test('text that is not JSON, or names a key twice, is refused', () {
      for (final text in [
        'hi', // a string needs its quotes
        '{"lower": "a"', // unfinished
        // jsonDecode would keep only the second
        '{"lower": {"text": "a"}, "lower": {"text": "b"}}',
        '{"endsWith": {"text": "a", "text": "b", "suffix": "c"}}',
      ]) {
        expect(() => parse(text), throwsFormatException, reason: text);
      }
    });

    test('a shape it does not know is refused, never guessed', () {
      final refused = <Object?>[
        <String, Object?>{}, // no operation named
        {'shout': 'a'}, // no such operation
        {'lower': 'a', 'endsWith': 'b'}, // two operations in one object
        {
          'endsWith': {'text': 'a'},
        }, // missing an operand
        {
          'endsWith': {'text': 'a', 'suffix': 'b', 'sufix': 'c'},
        }, // an operand it doesn't know
        {'endsWith': 'a'}, // two operands, but not named
        {'lower': 'a'}, // one operand, but not named
        {
          'lower': {'shout': 'a'},
        }, // an operand it doesn't know
        {
          'lower': {
            'text': {'shout': 'a'},
          },
        }, // a bad expression inside a good one
        ['lower', 'a'], // a list is a sequence, never an operation
        2.5, // only whole numbers
        null,
      ];

      for (final json in refused) {
        expect(
          () => expressionOf(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('a refusal says where in the tree it is', () {
      expect(
        () => expressionOf({
          'endsWith': {
            'text': {
              'lower': {
                'text': {'shout': 'a'},
              },
            },
            'suffix': '.docx',
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('/endsWith/text/lower/text'),
          ),
        ),
      );
    });
  });

  group('whole numbers', () {
    test('a bare JSON integer is a whole number', () {
      expect(parse('2'), equals(Literal(WholeNumber.of(2))));
      expect(parse('-3'), equals(Literal(WholeNumber.of(-3))));
      expect(parse('0'), equals(Literal(WholeNumber.of(0))));
    });

    test('3.0 is the whole number 3, as checked_json reads one', () {
      expect(parse('3.0'), equals(Literal(WholeNumber.of(3))));
      expect(expressionOf(3.0), equals(Literal(WholeNumber.of(3))));
    });

    test('reads one inside a list and a record', () {
      expect(
        parse(
          '{"listOf": {"items": [1, {"recordOf": {"entries": {"n": 2}}}]}}',
        ),
        equals(
          ListOf(
            items: [
              Literal(WholeNumber.of(1)),
              RecordOf(
                entries: {RecordKey.of('n'): Literal(WholeNumber.of(2))},
              ),
            ],
          ),
        ),
      );
    });

    test('±(2^53 - 1) is taken, and one past it is refused', () {
      expect(
        parse('9007199254740991'),
        equals(Literal(WholeNumber.of(WholeNumber.max))),
      );
      expect(
        parse('-9007199254740991'),
        equals(Literal(WholeNumber.of(-WholeNumber.max))),
      );
      // Past the bound in text, checked_json refuses before TEL sees it.
      expect(() => parse('9007199254740992'), throwsFormatException);
      // Already decoded, TEL refuses it itself.
      for (final n in [
        WholeNumber.max + 1,
        -WholeNumber.max - 1,
        9007199254740992.0,
      ]) {
        expect(() => expressionOf(n), throwsFormatException, reason: '$n');
      }
    });

    test('a fraction whose double is whole is refused, not rounded', () {
      // Each decodes to a whole double: 2, 2^53 - 1 and 0.
      for (final text in [
        '2.0000000000000001',
        '9007199254740990.6',
        '1e-400',
        '{"listOf": {"items": [2.0000000000000001]}}',
      ]) {
        expect(() => parse(text), throwsFormatException, reason: text);
      }
      // Written whole, it is still read.
      expect(parse('1.5e1'), equals(Literal(WholeNumber.of(15))));
      expect(parse('0e-5'), equals(Literal(WholeNumber.of(0))));
    });

    test('a number too large for a double is refused', () {
      expect(() => parse('1e400'), throwsFormatException);
    });

    test('a fraction is refused and the refusal says where', () {
      expect(() => parse('2.5'), throwsFormatException);
      expect(
        () => parse('{"listOf": {"items": [1, 2.5]}}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('/listOf/items/1'),
          ),
        ),
      );
    });

    test('WholeNumber is built only within ±max', () {
      expect(WholeNumber.parse(WholeNumber.max + 1), isNull);
      expect(WholeNumber.parse(-WholeNumber.max - 1), isNull);
      expect(() => WholeNumber.of(WholeNumber.max + 1), throwsArgumentError);
      expect(WholeNumber.parse(-WholeNumber.max)?.value, -WholeNumber.max);
    });

    test('equal whole numbers are equal, and differ from text', () {
      expect(WholeNumber.of(2), equals(WholeNumber.of(2)));
      expect(WholeNumber.of(2).hashCode, WholeNumber.of(2).hashCode);
      expect(WholeNumber.of(2), isNot(equals(Text('2'))));
    });
  });

  group('if', () {
    Matcher refusedAt(String location) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        endsWith('at: $location'),
      ),
    );

    test('reads a condition and its two branches', () {
      expect(
        parse(
          '{"if": {"condition": {"endsWith": {"text": {"parameterReference": '
          '{"parameter": "name"}}, "suffix": ".pdf"}}, '
          '"then": "a PDF", "otherwise": 3}}',
        ),
        equals(
          If(
            condition: EndsWith(
              text: ParameterReference(parameter: ParameterName.of('name')),
              suffix: Literal(Text('.pdf')),
            ),
            then: Literal(Text('a PDF')),
            otherwise: Literal(WholeNumber.of(3)),
          ),
        ),
      );
    });

    test('writes the shape TEL reads', () {
      expect(
        jsonEncode(
          If(
            condition: Literal(Boolean(false)),
            then: Literal(Text('a')),
            otherwise: Literal(Text('b')),
          ).toJson(),
        ),
        '{"if":{"condition":false,"otherwise":"b","then":"a"}}',
      );
    });

    test('is one node over its three operands', () {
      final expression = If(
        condition: Literal(Boolean(true)),
        then: Lower(text: Literal(Text('ab'))),
        otherwise: Literal(Text('c')),
      );
      expect(expression.nodeCount, 5);
      expect(expression.depth, 3);
      expect(expression.codePointCount, 3);
    });

    test('takes exactly condition, then and otherwise', () {
      final refused = <(Object?, String)>[
        ({'if': 'a'}, '/if'),
        (
          {
            'if': {'condition': true, 'then': 'a'},
          },
          '/if',
        ),
        (
          {
            'if': {'condition': true, 'then': 'a', 'otherwise': 'b', 'x': 1},
          },
          '/if',
        ),
        (
          {
            'if': {'condition': true, 'then': 'a', 'else': 'b'},
          },
          '/if/otherwise',
        ),
        (
          {
            'if': {'condition': true, 'then': 'a', 'otherwise': null},
          },
          '/if/otherwise',
        ),
        (
          {
            'if': {
              'condition': [true],
              'then': 'a',
              'otherwise': 'b',
            },
          },
          '/if/condition',
        ),
      ];
      for (final (json, at) in refused) {
        expect(() => expressionOf(json), refusedAt(at), reason: '$json');
      }
    });

    test('an if past the tree limits is refused where it stands', () {
      Expression deep = Literal(Boolean(true));
      for (var i = 1; i < BoundedTree.maxDepth; i++) {
        deep = Lower(text: deep);
      }
      expect(
        If.withOperands(
          condition: deep,
          then: Literal(Text('a')),
          otherwise: Literal(Text('b')),
        ),
        isNull,
      );
      expect(
        () => If(
          condition: deep,
          then: Literal(Text('a')),
          otherwise: Literal(Text('b')),
        ),
        throwsArgumentError,
      );
    });
  });

  group('parameter references', () {
    test('reads a reference to a parameter by name', () {
      expect(
        parse('{"parameterReference": {"parameter": "number"}}'),
        equals(ParameterReference(parameter: ParameterName.of('number'))),
      );
    });

    test('a reference can sit wherever an expression can', () {
      expect(
        parse(
          '{"lower": {"text": '
          '{"parameterReference": {"parameter": "title"}}}}',
        ),
        equals(
          Lower(text: ParameterReference(parameter: ParameterName.of('title'))),
        ),
      );
    });

    test('a name of 30 grapheme clusters is read; 31 is refused', () {
      final thirty = 'a' * 30;
      expect(
        parse('{"parameterReference": {"parameter": "$thirty"}}'),
        equals(ParameterReference(parameter: ParameterName.of(thirty))),
      );
      expect(
        () => parse('{"parameterReference": {"parameter": "${thirty}a"}}'),
        throwsFormatException,
      );
    });

    test('a name is counted in code points, not UTF-16 units', () {
      // Each emoji is 2 UTF-16 units but 1 code point.
      final thirtyEmoji = '🙂' * 30;
      expect(
        expressionOf({
          'parameterReference': {'parameter': thirtyEmoji},
        }),
        equals(ParameterReference(parameter: ParameterName.of(thirtyEmoji))),
      );
    });

    test('a name is counted in grapheme clusters, not code points', () {
      // `e` and a combining acute accent: 1 cluster, 2 code points.
      const decomposedE = 'e\u0301';
      expect(ParameterName.parse(decomposedE * 30), isNotNull);
      expect(ParameterName.parse(decomposedE * 31), isNull);
      // A family emoji joined by zero-width joiners: 1 cluster, 7 code points.
      const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
      expect(ParameterName.parse(family * 17), isNotNull); // 119 code points
    });

    test('a name past 120 code points is refused, however few clusters', () {
      // One cluster: `e` and a run of combining acute accents.
      expect(ParameterName.parse('e${'\u0301' * 119}'), isNotNull);
      expect(ParameterName.parse('e${'\u0301' * 120}'), isNull);
      expect(
        () => ParameterName.of('e${'\u0301' * 120}'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'must be 1 to 30 grapheme clusters and at most 120 code points',
          ),
        ),
      );
    });

    test('a bad parameter is refused at /parameterReference/parameter', () {
      final refused = <Object?>[
        42, // not a string
        null, // not a string
        '', // empty
        'a' * 31, // too long
      ];

      for (final parameter in refused) {
        expect(
          () => expressionOf({
            'parameterReference': {'parameter': parameter},
          }),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('/parameterReference/parameter'),
            ),
          ),
          reason: '$parameter',
        );
      }
    });

    test('a reference that is not one named operand is refused', () {
      final refused = <Object?>[
        {'parameterReference': 'number'}, // the name, but not named
        {
          'parameterReference': {'name': 'number'},
        }, // an operand it doesn't know
        {
          'parameterReference': {'parameter': 'number', 'extra': 'x'},
        }, // an operand too many
        {'parameterReference': <String, Object?>{}}, // no operand
      ];

      for (final json in refused) {
        expect(
          () => expressionOf(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });

  group('lists', () {
    final title = ParameterReference(parameter: ParameterName.of('title'));

    test('reads a list of expressions, in order', () {
      expect(
        parse(
          '{"listOf": {"items": ["report", '
          '{"parameterReference": {"parameter": "title"}}]}}',
        ),
        equals(ListOf(items: [Literal(Text('report')), title])),
      );
    });

    test('reads an empty list, and a list inside a list', () {
      expect(parse('{"listOf": {"items": []}}'), equals(ListOf(items: [])));
      expect(
        parse('{"listOf": {"items": [{"listOf": {"items": [true]}}]}}'),
        equals(
          ListOf(
            items: [
              ListOf(items: [Literal(Boolean(true))]),
            ],
          ),
        ),
      );
    });

    test('100 items are read; 101 are refused at /listOf/items', () {
      List<Object?> strings(int n) => [for (var i = 0; i < n; i++) '$i'];

      expect(
        expressionOf({
          'listOf': {'items': strings(100)},
        }),
        isA<ListOf>().having((l) => l.items, 'items', hasLength(100)),
      );
      expect(
        () => expressionOf({
          'listOf': {'items': strings(101)},
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('/listOf/items'),
          ),
        ),
      );
    });

    test('a bad item is refused at its place in the list', () {
      expect(
        () => expressionOf({
          'listOf': {
            'items': [
              'ok',
              {'shout': 'a'},
            ],
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('/listOf/items/1'),
          ),
        ),
      );
    });

    test('a list that is not one named array of items is refused', () {
      final refused = <Object?>[
        ['a', 'b'], // a bare array
        {
          'listOf': ['a', 'b'],
        }, // the items, but not named
        {
          'listOf': {'items': 'a'},
        }, // items that are not an array
        {
          'listOf': {'item': <Object?>[]},
        }, // an operand it doesn't know
        {
          'listOf': {'items': <Object?>[], 'extra': 'x'},
        }, // an operand too many
      ];

      for (final json in refused) {
        expect(
          () => expressionOf(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('lists compare by their items, in order', () {
      final a = Literal(Text('a'));
      final b = Literal(Text('b'));

      expect(ListOf(items: [a, b]), equals(ListOf(items: [a, b])));
      expect(
        ListOf(items: [a, b]).hashCode,
        equals(ListOf(items: [a, b]).hashCode),
      );
      expect(ListOf(items: [a, b]), isNot(equals(ListOf(items: [b, a]))));
      expect(
        ListValue([Text('a'), Boolean(true)]),
        equals(ListValue([Text('a'), Boolean(true)])),
      );
      expect(ListValue([Text('a')]), isNot(equals(ListValue([]))));
    });

    test('changing the list passed in changes neither', () {
      final expressions = <Expression>[Literal(Text('a'))];
      final list = ListOf(items: expressions);
      expressions.add(Literal(Text('b')));
      expect(list.items, hasLength(1));

      final values = <Value>[Text('a')];
      final value = ListValue(values);
      values.add(Text('b'));
      expect(value.items, hasLength(1));
    });

    test('building a list over the cap in Dart is a programming error', () {
      expect(
        () => ListOf(items: [for (var i = 0; i < 101; i++) Literal(Text('x'))]),
        throwsArgumentError,
      );
      expect(
        ListOf.withItems([for (var i = 0; i < 101; i++) Literal(Text('x'))]),
        isNull,
      );
    });
  });

  group('records', () {
    final title = ParameterReference(parameter: ParameterName.of('title'));

    Matcher refusedAt(String location) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        endsWith('at: $location'),
      ),
    );

    test('reads a record of expressions under keys', () {
      expect(
        parse(
          '{"recordOf": {"entries": {"name": "report", '
          '"title": {"parameterReference": {"parameter": "title"}}}}}',
        ),
        equals(
          RecordOf(
            entries: {
              RecordKey.of('name'): Literal(Text('report')),
              RecordKey.of('title'): title,
            },
          ),
        ),
      );
    });

    test('reads an empty record, and lists and records inside one', () {
      expect(
        parse('{"recordOf": {"entries": {}}}'),
        equals(RecordOf(entries: {})),
      );
      expect(
        parse(
          '{"recordOf": {"entries": {'
          '"tags": {"listOf": {"items": ["a"]}}, '
          '"inner": {"recordOf": {"entries": {"on": true}}}}}}',
        ),
        equals(
          RecordOf(
            entries: {
              RecordKey.of('tags'): ListOf(items: [Literal(Text('a'))]),
              RecordKey.of('inner'): RecordOf(
                entries: {RecordKey.of('on'): Literal(Boolean(true))},
              ),
            },
          ),
        ),
      );
    });

    test('a key written twice is refused', () {
      expect(
        () => parse('{"recordOf": {"entries": {"a": "x", "a": "y"}}}'),
        throwsFormatException,
      );
    });

    test('100 entries are read; 101 are refused at /recordOf/entries', () {
      Map<String, Object?> strings(int n) => {
        for (var i = 0; i < n; i++) 'k$i': '$i',
      };

      expect(
        expressionOf({
          'recordOf': {'entries': strings(100)},
        }),
        isA<RecordOf>().having((r) => r.entries, 'entries', hasLength(100)),
      );
      expect(
        () => expressionOf({
          'recordOf': {'entries': strings(101)},
        }),
        refusedAt('/recordOf/entries'),
      );
    });

    test('keys of 1 to 64 grapheme clusters are read; others are refused', () {
      final longest = '🙂' * 64; // 64 code points, 128 UTF-16 units
      expect(
        expressionOf({
          'recordOf': {
            'entries': {longest: 'x'},
          },
        }),
        equals(RecordOf(entries: {RecordKey.of(longest): Literal(Text('x'))})),
      );
      expect(
        () => expressionOf({
          'recordOf': {
            'entries': {'a' * 65: 'x'},
          },
        }),
        refusedAt('/recordOf/entries/${'a' * 65}'),
      );
      expect(
        () => expressionOf({
          'recordOf': {
            'entries': {'': 'x'},
          },
        }),
        refusedAt('/recordOf/entries/'),
      );
    });

    test('a key is 64 clusters and at most 256 code points', () {
      const decomposedE = 'e\u0301'; // 1 cluster, 2 code points
      expect(RecordKey.parse(decomposedE * 64), isNotNull);
      expect(RecordKey.parse(decomposedE * 65), isNull);
      // One cluster: `e` and a run of combining acute accents.
      expect(RecordKey.parse('e${'\u0301' * 255}'), isNotNull);
      final tooManyCodePoints = 'e${'\u0301' * 256}';
      expect(RecordKey.parse(tooManyCodePoints), isNull);
      expect(
        () => expressionOf({
          'recordOf': {
            'entries': {tooManyCodePoints: 'x'},
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith(
              'key must be 1 to 64 grapheme clusters and at most 256 '
              'code points, at: ',
            ),
          ),
        ),
      );
    });

    test('a bad entry is refused under its key, with ~ and / escaped', () {
      expect(
        () => expressionOf({
          'recordOf': {
            'entries': {
              'ok': 'fine',
              'a/b~c': {'shout': 'a'},
            },
          },
        }),
        refusedAt('/recordOf/entries/a~1b~0c'),
      );
    });

    test('a record that is not one named object of entries is refused', () {
      final refused = <Object?>[
        {
          'recordOf': {'a': 'b'},
        }, // the entries, but not named
        {
          'recordOf': {'entries': 'a'},
        }, // entries that are not an object
        {
          'recordOf': {'entries': <Object?>[]},
        }, // entries as an array
        {
          'recordOf': {'entry': <String, Object?>{}},
        }, // an operand it doesn't know
        {
          'recordOf': {'entries': <String, Object?>{}, 'extra': 'x'},
        }, // an operand too many
      ];

      for (final json in refused) {
        expect(
          () => expressionOf(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('records compare by their entries, in any order', () {
      final a = Literal(Text('a'));
      final b = Literal(Text('b'));
      final x = RecordKey.of('x');
      final y = RecordKey.of('y');

      expect(
        RecordOf(entries: {x: a, y: b}),
        equals(RecordOf(entries: {y: b, x: a})),
      );
      expect(
        RecordOf(entries: {x: a, y: b}).hashCode,
        equals(RecordOf(entries: {y: b, x: a}).hashCode),
      );
      expect(
        RecordOf(entries: {x: a, y: b}),
        isNot(equals(RecordOf(entries: {x: b, y: a}))),
      );
      expect(
        RecordOf(entries: {x: a}),
        isNot(equals(RecordOf(entries: {y: a}))),
      );
      expect(
        RecordValue({x: Text('a'), y: Boolean(true)}),
        equals(RecordValue({y: Boolean(true), x: Text('a')})),
      );
      expect(RecordValue({x: Text('a')}), isNot(equals(RecordValue({}))));
    });

    test('changing the map passed in changes neither', () {
      final expressions = <RecordKey, Expression>{
        RecordKey.of('a'): Literal(Text('a')),
      };
      final record = RecordOf(entries: expressions);
      expressions[RecordKey.of('b')] = Literal(Text('b'));
      expect(record.entries, hasLength(1));

      final values = <RecordKey, Value>{RecordKey.of('a'): Text('a')};
      final value = RecordValue(values);
      values[RecordKey.of('b')] = Text('b');
      expect(value.entries, hasLength(1));
    });

    test('building over a cap in Dart is a programming error', () {
      final tooMany = {
        for (var i = 0; i < 101; i++) RecordKey.of('k$i'): Literal(Text('x')),
      };
      expect(() => RecordOf(entries: tooMany), throwsArgumentError);
      expect(RecordOf.withEntries(tooMany), isNull);
      expect(() => RecordKey.of(''), throwsArgumentError);
      expect(RecordKey.parse('a' * 65), isNull);
    });
  });

  group('writing back', () {
    final every = <Expression>[
      Literal(Text('report.pdf')),
      Literal(Text('')),
      Literal(Boolean(false)),
      Literal(WholeNumber.of(2)),
      Literal(WholeNumber.of(-WholeNumber.max)),
      Lower(text: Literal(Text('A'))),
      EndsWith(text: Literal(Text('a.pdf')), suffix: Literal(Text('.pdf'))),
      If(
        condition: Literal(Boolean(true)),
        then: Literal(Text('yes')),
        otherwise: Lower(text: Literal(Text('NO'))),
      ),
      ParameterReference(parameter: ParameterName.of('number')),
      ListOf(items: []),
      RecordOf(entries: {}),
      ListOf(
        items: [
          Literal(WholeNumber.of(1)),
          RecordOf(
            entries: {
              RecordKey.of('a/b~c'): ListOf(
                items: [
                  Lower(
                    text: ParameterReference(parameter: ParameterName.of('t')),
                  ),
                ],
              ),
              RecordKey.of('on'): Literal(Boolean(true)),
            },
          ),
        ],
      ),
    ];

    test('parseDecoded reads every kind back as an equal expression', () {
      for (final e in every) {
        expect(expressionOf(e.toJson()), equals(e), reason: '${e.toJson()}');
      }
    });

    test('parse reads the encoded text back as an equal expression', () {
      for (final e in every) {
        final text = jsonEncode(e.toJson());
        expect(parse(text), equals(e), reason: text);
      }
    });

    test('writes keys sorted, so one expression has one spelling', () {
      expect(
        jsonEncode(
          EndsWith(
            text: Lower(text: Literal(Text('REPORT.PDF'))),
            suffix: Literal(WholeNumber.of(3)),
          ).toJson(),
        ),
        '{"endsWith":{"suffix":3,"text":{"lower":{"text":"REPORT.PDF"}}}}',
      );
    });
  });

  group('values as JSON', () {
    final every = <Value>[
      Text('report.pdf'),
      Text(''),
      Boolean(true),
      WholeNumber.of(0),
      WholeNumber.of(WholeNumber.max),
      WholeNumber.of(-WholeNumber.max),
      ListValue([]),
      RecordValue({}),
      ListValue([
        Text('a'),
        RecordValue({
          RecordKey.of('a/b~c'): ListValue([WholeNumber.of(3)]),
          RecordKey.of('on'): Boolean(false),
        }),
      ]),
    ];

    test('fromJson reads every kind back as an equal value', () {
      for (final v in every) {
        expect(valueOf(v.toJson()), equals(v), reason: '${v.toJson()}');
      }
    });

    test('fromJson reads the JsonValue checked_json decodes from text', () {
      for (final v in every) {
        final text = jsonEncode(v.toJson());
        expect(Value.fromJson(JsonValue.decode(text)), equals(v), reason: text);
      }
    });

    test('a name and a key print as the text they hold', () {
      expect('${ParameterName.of('title')}', 'title');
      expect('${RecordKey.of('n')}', 'n');
    });

    test('toJson writes the JSON a reader expects', () {
      expect(
        jsonEncode(
          RecordValue({
            RecordKey.of('n'): WholeNumber.of(2),
            RecordKey.of('xs'): ListValue([Text('a'), Boolean(true)]),
          }).toJson(),
        ),
        '{"n":2,"xs":["a",true]}',
      );
    });

    test('3.0 reads as the whole number 3', () {
      expect(valueOf(3.0), equals(WholeNumber.of(3)));
    });

    test('the same object is data as a value and an operation as an '
        'expression', () {
      const json = {
        'lower': {'text': 'A'},
      };
      expect(
        valueOf(json),
        equals(
          RecordValue({
            RecordKey.of('lower'): RecordValue({
              RecordKey.of('text'): Text('A'),
            }),
          }),
        ),
      );
      expect(expressionOf(json), equals(Lower(text: Literal(Text('A')))));
    });

    test('refuses what is not a value, saying where', () {
      final refused = <(Object?, String)>[
        (null, ''),
        (2.5, ''),
        (1e21, ''), // whole, but past WholeNumber.max
        ([1, null], '/1'),
        (
          {
            'a/b': [2.5],
          },
          '/a~1b/0',
        ),
        ({'': 1}, '/'),
        ({'k' * 65: 1}, '/${'k' * 65}'),
      ];
      for (final (json, at) in refused) {
        expect(
          () => valueOf(json),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              endsWith('at: $at'),
            ),
          ),
          reason: '$json',
        );
      }
    });
  });

  group('limits', () {
    Matcher refusedAt(String location) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        endsWith('at: $location'),
      ),
    );

    test('text holds up to 16,384 code points', () {
      expect(Text.parse('a' * Text.maxLength)?.text, hasLength(16384));
      expect(Text.parse('a' * (Text.maxLength + 1)), isNull);
      expect(() => Text('a' * (Text.maxLength + 1)), throwsArgumentError);
    });

    test('text counts code points, not UTF-16 code units', () {
      // Each emoji is 1 code point written as 2 UTF-16 code units.
      expect(Text.parse('😀' * Text.maxLength), isNotNull);
      expect(Text.parse('😀' * (Text.maxLength + 1)), isNull);
    });

    test('parse and Value.fromJson refuse text over the cap where it is', () {
      final long = 'a' * (Text.maxLength + 1);
      expect(
        () => expressionOf({
          'lower': {'text': long},
        }),
        refusedAt('/lower/text'),
      );
      expect(() => valueOf([long]), refusedAt('/0'));
    });

    test('a list or record value holds up to 100, as ListOf and RecordOf', () {
      final texts = [for (var i = 0; i < 101; i++) Text('x')];
      expect(ListValue.withItems(texts.sublist(1)), isNotNull);
      expect(ListValue.withItems(texts), isNull);
      expect(() => ListValue(texts), throwsArgumentError);
      final entries = {
        for (var i = 0; i < 101; i++) RecordKey.of('k$i'): Text('x'),
      };
      expect(RecordValue.withEntries(entries), isNull);
      expect(() => RecordValue(entries), throwsArgumentError);
      expect(
        () => valueOf({'xs': texts.map((t) => t.text).toList()}),
        refusedAt('/xs'),
      );
      expect(
        () => valueOf({for (final k in entries.keys) k.key: 1}),
        refusedAt(''),
      );
    });

    test('a tree counts its nodes and levels', () {
      final value = ListValue([Text('a'), ListValue([])]);
      expect(value.nodeCount, 3);
      expect(value.depth, 2);
      final expression = EndsWith(
        text: Lower(text: Literal(Text('A'))),
        suffix: Literal(Text('a')),
      );
      expect(expression.nodeCount, 4);
      expect(expression.depth, 3);
    });

    test('an expression nests up to 32 levels, each operation one level', () {
      Expression lowers(int n) {
        Expression e = Literal(Text('A'));
        for (var i = 0; i < n; i++) {
          e = Lower(text: e);
        }
        return e;
      }

      expect(lowers(31).depth, BoundedTree.maxDepth);
      expect(Lower.withText(lowers(31)), isNull);
      expect(() => Lower(text: lowers(31)), throwsArgumentError);

      Object? lowersJson(int n) {
        Object? json = 'A';
        for (var i = 0; i < n; i++) {
          json = {
            'lower': {'text': json},
          };
        }
        return json;
      }

      expect(expressionOf(lowersJson(31)).depth, 32);
      // Refused on the way down, at the operand that would be level 33.
      expect(() => expressionOf(lowersJson(32)), refusedAt('/lower/text' * 32));
    });

    test('a value nests up to 32 levels', () {
      Object? nested(int n) {
        Object? json = <Object?>[];
        for (var i = 1; i < n; i++) {
          json = [json];
        }
        return json;
      }

      expect(valueOf(nested(32)).depth, 32);
      expect(() => valueOf(nested(33)), refusedAt('/0' * 32));
    });

    test('the deepest JsonValue checked_json builds is refused at 32', () {
      // jsonDecode has no nesting limit, but no JsonValue nests past
      // jsonObjectNestingLimit, so that is the deepest input a reader meets.
      String nestedText(int levels) => '[' * levels + ']' * levels;
      final deepest = JsonValue.decode(nestedText(jsonObjectNestingLimit));
      expect(() => Value.fromJson(deepest), refusedAt('/0' * 32));
      expect(
        () => JsonValue.decode(nestedText(jsonObjectNestingLimit + 1)),
        throwsFormatException,
      );

      // Each lower is two objects deep.
      const lowerCount = jsonObjectNestingLimit ~/ 2;
      final lowers = JsonValue.decode(
        '${'{"lower": {"text": ' * lowerCount}"A"${'}}' * lowerCount}',
      );
      expect(() => parseDecoded(lowers), refusedAt('/lower/text' * 32));
    });

    test('a tree holds up to 10,000 nodes', () {
      // 1 outer list + 100 inner lists, each 1 + width texts.
      List<List<String>> grid(int width) => [
        for (var i = 0; i < 100; i++) [for (var j = 0; j < width; j++) 'x'],
      ];
      expect(valueOf(grid(98)).nodeCount, 1 + 100 * 99);
      expect(() => valueOf(grid(99)), refusedAt(''));

      Object listOf(Object items) => {
        'listOf': {'items': items},
      };
      Object gridExpression(int width) =>
          listOf([for (final row in grid(width)) listOf(row)]);
      expect(expressionOf(gridExpression(98)).nodeCount, 1 + 100 * 99);
      expect(() => expressionOf(gridExpression(99)), refusedAt('/listOf'));
    });

    test('every node with children refuses a tree past the limits', () {
      // 1 + 100 * 100 = 10,001 nodes: each child is within the limits.
      final wide = ListValue([for (var i = 0; i < 99; i++) Text('x')]);
      final wideExpression = ListOf(
        items: [for (var i = 0; i < 99; i++) Literal(Text('x'))],
      );
      final keys = [for (var i = 0; i < 100; i++) RecordKey.of('k$i')];
      expect(RecordValue.withEntries({for (final k in keys) k: wide}), isNull);
      expect(
        RecordOf.withEntries({for (final k in keys) k: wideExpression}),
        isNull,
      );

      // A chain at 32 levels has no room for an operation over it.
      Expression chain = Literal(Text('A'));
      for (var i = 0; i < 31; i++) {
        chain = Lower(text: chain);
      }
      expect(
        EndsWith.withOperands(text: chain, suffix: Literal(Text('a'))),
        isNull,
      );
    });

    test('a refusal in Dart names the limit that was passed', () {
      final texts = [for (var i = 0; i < 101; i++) Text('x')];
      expect(
        () => ListValue(texts),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.invalidValue, 'invalidValue', 101)
              .having((e) => e.message, 'message', 'is over 100'),
        ),
      );
      Matcher refusedWith(String message) => throwsA(
        isA<ArgumentError>().having((e) => e.message, 'message', message),
      );

      Value nest(Value v, int n) => n == 0 ? v : nest(ListValue([v]), n - 1);
      expect(
        () => ListValue([nest(Text('x'), 31)]),
        refusedWith('nests deeper than 32 levels'),
      );

      final row = ListValue([for (var i = 0; i < 99; i++) Text('x')]);
      expect(
        () => ListValue([for (var i = 0; i < 100; i++) row]),
        refusedWith('holds more than 10000 nodes'),
      );

      final full = Text('a' * Text.maxLength);
      expect(
        () => ListValue([for (var i = 0; i < 65; i++) full]),
        refusedWith('holds more than 1048576 code points of text'),
      );
    });

    test('a tree holds up to 1,048,576 code points of text', () {
      final full = Text('a' * Text.maxLength);
      final sixtyFour = [for (var i = 0; i < 64; i++) full];
      expect(ListValue(sixtyFour).codePointCount, BoundedTree.maxCodePoints);
      expect(ListValue.withItems([...sixtyFour, Text('a')]), isNull);
      expect(
        () => valueOf([for (var i = 0; i < 65; i++) full.text]),
        refusedAt(''),
      );
    });

    test('record keys and parameter names count as text', () {
      final full = Text('a' * Text.maxLength);
      // 64 full texts are exactly the limit, so the keys push it over.
      final entries = {for (var i = 0; i < 64; i++) RecordKey.of('k$i'): full};
      expect(RecordValue.withEntries(entries), isNull);
      expect(RecordValue({RecordKey.of('key'): Text('ab')}).codePointCount, 5);
      expect(
        ParameterReference(parameter: ParameterName.of('title')).codePointCount,
        5,
      );
      expect(Literal(Text('😀b')).codePointCount, 2);
    });

    test('a tree of groups each within the limits is refused at the top', () {
      // One group is 1 + 98 * 101 = 9,899 nodes, within the limit; two are
      // past it, so the refusal names the list that holds them. Two, not
      // more, keep the JSON under checked_json's jsonValueCountLimit, which
      // would refuse it first.
      final group = [
        for (var i = 0; i < 98; i++) List<Object?>.filled(100, true),
      ];
      expect(() => valueOf(List<Object?>.filled(2, group)), refusedAt(''));

      final groupExpression = {
        'listOf': {
          'items': [
            for (var i = 0; i < 98; i++)
              {
                'listOf': {'items': List<Object?>.filled(100, true)},
              },
          ],
        },
      };
      expect(
        () => expressionOf({
          'listOf': {'items': List<Object?>.filled(2, groupExpression)},
        }),
        refusedAt('/listOf'),
      );
    });

    test('text over twice the cap in UTF-16 is refused', () {
      expect(Text.parse('a' * (Text.maxLength * 2 + 1)), isNull);
      // Between 1 and 2 times the cap, code points decide.
      // 16,384 code points in 32,767 UTF-16 code units.
      expect(Text.parse('😀' * (Text.maxLength - 1) + 'a'), isNotNull);
      expect(Text.parse('a' * (Text.maxLength * 2)), isNull);
    });

    test('filling cannot build a tree past the limits', () {
      // Each argument is within the limits; a list of them is not.
      final wide = ListValue([
        for (var i = 0; i < 100; i++) ListValue([Text('x')]),
      ]);
      expect(wide.nodeCount, 201);
      expect(ListValue.withItems([for (var i = 0; i < 50; i++) wide]), isNull);
    });
  });

  group('tree sizes', () {
    test('a leaf\'s size is the size of the value it stands for', () {
      expect(TreeSize.of(WholeNumber.of(7)), TreeSize.wholeNumber);
      expect(TreeSize.of(const Boolean(true)), TreeSize.boolean);
      expect(TreeSize.of(Text('héllo 🌍')), TreeSize.text(7));
    });

    test('a parent over sizes is the size of the parent built', () {
      final record = RecordValue({
        RecordKey.of('name'): Text('report'),
        RecordKey.of('tags'): ListValue([Text('a'), Text('bc')]),
        RecordKey.of('n'): WholeNumber.of(3),
      });
      final size = TreeSize.parentOf(
        [
          TreeSize.text(6),
          TreeSize.parentOf([TreeSize.text(1), TreeSize.text(2)]),
          TreeSize.wholeNumber,
        ],
        ownCodePoints: [
          'name',
          'tags',
          'n',
        ].map((k) => RecordKey.of(k).codePointCount).fold(0, (a, b) => a + b),
      );
      expect(size, TreeSize.of(record));
    });

    test('copies of one child are the size of the list built from them', () {
      final item = ListValue([Text('xyz'), WholeNumber.of(1)]);
      final list = ListValue(List.filled(40, item));
      expect(TreeSize.parentOfCopies(40, TreeSize.of(item)), TreeSize.of(list));
      expect(
        TreeSize.parentOfCopies(40, TreeSize.of(item)),
        TreeSize.parentOf(List.filled(40, TreeSize.of(item))),
      );
    });

    test('no copies, or no children, is a leaf: one node, one level', () {
      final empty = TreeSize.of(ListValue([]));
      expect(TreeSize.parentOfCopies(0, TreeSize.text(500)), empty);
      expect(TreeSize.parentOf([]), empty);
      expect(
        TreeSize.parentOfCopies(0, TreeSize.text(500), ownCodePoints: 4),
        TreeSize.text(4),
      );
    });

    test('a size past the limits keeps its count and names the limit '
        'in the words a refusal uses', () {
      final wide = ListValue([
        for (var i = 0; i < 100; i++) ListValue([Text('x')]),
      ]);
      final size = TreeSize.parentOfCopies(50, TreeSize.of(wide));
      expect(size.nodeCount, 1 + 50 * 201);
      expect(size.limitPassed, 'holds more than 10000 nodes');
      expect(
        () => ListValue(List.filled(50, wide)),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            size.limitPassed,
          ),
        ),
      );
      expect(TreeSize.of(wide).limitPassed, isNull);
      expect(
        TreeSize.text(BoundedTree.maxCodePoints + 1).limitPassed,
        'holds more than 1048576 code points of text',
      );
    });

    test('copies nested past 64 bits stop at the ceiling', () {
      var size = TreeSize.text(Text.maxLength);
      for (var level = 0; level < 32; level++) {
        size = TreeSize.parentOfCopies(ListValue.maxItems, size);
      }
      expect(size.nodeCount, TreeSize.ceiling);
      expect(size.codePointCount, TreeSize.ceiling);
      expect(size.depth, 33);
      expect(size.limitPassed, 'nests deeper than 32 levels');

      final summed = TreeSize.parentOf([size, size, size]);
      expect(summed.nodeCount, TreeSize.ceiling);
      expect(summed.codePointCount, TreeSize.ceiling);

      final squared = TreeSize.parentOfCopies(TreeSize.ceiling, size);
      expect(squared.nodeCount, TreeSize.ceiling);
      expect(squared.codePointCount, TreeSize.ceiling);
    });

    test('a negative count is refused', () {
      expect(() => TreeSize.text(-1), throwsArgumentError);
      expect(
        () => TreeSize.parentOfCopies(-1, TreeSize.boolean),
        throwsArgumentError,
      );
      expect(
        () => TreeSize.parentOf([], ownCodePoints: -1),
        throwsArgumentError,
      );
    });
  });
}

/// The expression [json], a plain value as Dart writes one, spells.
Expression expressionOf(Object? json) => parseDecoded(JsonValue.parse(json));

/// The value [json], a plain value as Dart writes one, holds.
Value valueOf(Object? json) => Value.fromJson(JsonValue.parse(json));
