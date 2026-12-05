import 'package:test/test.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart';

void main() {
  group('stage 1: parse', () {
    test('reads the same expression from decoded JSON', () {
      final expression = parseDecoded({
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
        42, // no numbers yet
        null,
      ];

      for (final json in refused) {
        expect(
          () => parseDecoded(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('a refusal says where in the tree it is', () {
      expect(
        () => parseDecoded({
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

    test('a name of 30 characters is read; 31 is refused', () {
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

    test('a name is counted in characters, not UTF-16 units', () {
      // Each emoji is 2 UTF-16 units but 1 character.
      final thirtyEmoji = '🙂' * 30;
      expect(
        parseDecoded({
          'parameterReference': {'parameter': thirtyEmoji},
        }),
        equals(ParameterReference(parameter: ParameterName.of(thirtyEmoji))),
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
          () => parseDecoded({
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
          () => parseDecoded(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });
}
