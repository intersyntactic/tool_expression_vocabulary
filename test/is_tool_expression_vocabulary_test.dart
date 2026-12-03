import 'package:test/test.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart';

void main() {
  group('stage 1: parse', () {
    test('reads the same expression from decoded JSON', () {
      final expression = parseDecoded({
        'endsWith': {
          'text': {'lower': 'REPORT.DOCX'},
          'suffix': '.docx',
        },
      });

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(Literal(Text('REPORT.DOCX'))),
            suffix: Literal(Text('.docx')),
          ),
        ),
      );
    });

    test('reads named operands in either order', () {
      final expression = parse(
        '{"endsWith": {"suffix": ".docx", "text": {"lower": "REPORT.DOCX"}}}',
      );

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(Literal(Text('REPORT.DOCX'))),
            suffix: Literal(Text('.docx')),
          ),
        ),
      );
    });

    test('reads JSON text', () {
      final expression = parse(
        '{"endsWith": {"text": {"lower": "REPORT.DOCX"}, "suffix": ".docx"}}',
      );

      expect(
        expression,
        equals(
          EndsWith(
            text: Lower(Literal(Text('REPORT.DOCX'))),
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
        '{"lower": "a", "lower": "b"}', // jsonDecode would keep only "b"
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
        {
          'lower': {'shout': 'a'},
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
              'lower': {'shout': 'a'},
            },
            'suffix': '.docx',
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('/endsWith/text/lower'),
          ),
        ),
      );
    });
  });
}
