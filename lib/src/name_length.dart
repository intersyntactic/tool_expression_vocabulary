import 'package:is_unicode_text/is_unicode_text.dart';

/// Whether [name] is 1 to [maxGraphemeClusters] grapheme clusters and at most
/// [maxCodePoints] code points. The code points are checked first: counting
/// them is cheap, and it bounds the work of finding the clusters.
bool nameWithinLimits(
  String name, {
  required int maxGraphemeClusters,
  required int maxCodePoints,
}) {
  if (name.isEmpty || name.length > maxCodePoints * 2) return false;
  if (name.runes.length > maxCodePoints) return false;
  return graphemeClusterCount(name) <= maxGraphemeClusters;
}
