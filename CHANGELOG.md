# Changelog

## 0.1.0 (unreleased)

- TEL's stage-1 expressions, moved from tool_expression_language: `Value`
  (`Text`, `Boolean`), the sealed `Expression` (`Literal`, `Lower`,
  `EndsWith`), and `parse` and `parseDecoded`.
- Values and expressions compare by what they hold: two trees built the same
  way are `==` and share a `hashCode`.
