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
`String` of JSON; `parseDecoded` takes a value something else already
decoded, such as an expression inside a larger document.

Each operation is an object with one key, its name:

```json
{"endsWith": {"text": "report.pdf", "suffix": ".pdf"}}
```

A refusal names where in the tree it happened, as a JSON Pointer.
