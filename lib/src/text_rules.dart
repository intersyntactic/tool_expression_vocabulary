import 'package:checked_json/checked_json.dart';
import 'package:is_unicode_text/is_unicode_text.dart';

/// Whether [name] is 1 to [maxGraphemeClusters] grapheme clusters, at most
/// [maxCodePoints] code points, and [isInterchangeText]. The code points are
/// checked first: counting them is cheap, and it bounds the work of the
/// other two.
bool nameKeepsRules(
  String name, {
  required int maxGraphemeClusters,
  required int maxCodePoints,
}) {
  if (name.isEmpty || name.length > maxCodePoints * 2) return false;
  if (name.runes.length > maxCodePoints) return false;
  if (!isInterchangeText(name)) return false;
  return graphemeClusterCount(name) <= maxGraphemeClusters;
}

/// What a refusal says text must have none of, as [isInterchangeText] puts
/// it.
const noRefusedCharacters = 'no lone surrogate or noncharacter';
