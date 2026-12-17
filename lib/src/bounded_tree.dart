/// A tree of values or expressions, which can't be built past [maxNodes]
/// nodes, [maxDepth] levels or [maxCodePoints] code points of text.
abstract interface class BoundedTree {
  /// The most nodes one tree holds, counting its root.
  static const maxNodes = 10000;

  /// The most levels one tree nests, a tree with no children being 1.
  static const maxDepth = 32;

  /// The most code points of text one tree holds, at most 4 MiB of UTF-8.
  static const maxCodePoints = 1048576;

  /// How many nodes this tree holds, counting itself.
  int get nodeCount;

  /// How many levels this tree nests, 1 when it has no children.
  int get depth;

  /// How many code points of text this tree holds: every text, record key
  /// and parameter name in it.
  int get codePointCount;
}

/// A tree's size: its nodes, its levels and the code points of its text.
typedef TreeSize = ({int nodeCount, int depth, int codePointCount});

/// The size of a node over [children] that holds [ownCodePoints] code points
/// of text itself. Each child was built within the limits, so no count comes
/// near overflowing.
TreeSize _sizeOver(Iterable<BoundedTree> children, int ownCodePoints) {
  var nodeCount = 1;
  var deepestChild = 0;
  var codePointCount = ownCodePoints;
  for (final child in children) {
    nodeCount += child.nodeCount;
    codePointCount += child.codePointCount;
    if (child.depth > deepestChild) deepestChild = child.depth;
  }
  return (
    nodeCount: nodeCount,
    depth: deepestChild + 1,
    codePointCount: codePointCount,
  );
}

/// Which of [BoundedTree]'s limits [size] passes, in the words a refusal
/// uses, or null when it is within all of them.
String? _limitPassed(TreeSize size) {
  if (size.depth > BoundedTree.maxDepth) {
    return 'nests deeper than ${BoundedTree.maxDepth} levels';
  }
  if (size.nodeCount > BoundedTree.maxNodes) {
    return 'holds more than ${BoundedTree.maxNodes} nodes';
  }
  if (size.codePointCount > BoundedTree.maxCodePoints) {
    return 'holds more than ${BoundedTree.maxCodePoints} code points of text';
  }
  return null;
}

/// The size of a node over [children] that holds [ownCodePoints] code points
/// of text itself, such as its record keys, or null when it is past one of
/// [BoundedTree]'s limits.
TreeSize? measureParent(
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) {
  final size = _sizeOver(children, ownCodePoints);
  return _limitPassed(size) == null ? size : null;
}

/// Which of [BoundedTree]'s limits a node over [children] passes, for a
/// refusal when [measureParent] gave null for the same arguments.
String overTreeLimits(
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) =>
    _limitPassed(_sizeOver(children, ownCodePoints)) ??
    'holds more than ${BoundedTree.maxCodePoints} code points of text';

/// Refuses, at the JSON Pointer [at], a node whose [children] read so far
/// already pass one of [BoundedTree]'s limits. A reader calls it after each
/// child, so it stops within one child of the limit instead of reading every
/// child first.
void refuseIfOverTreeLimits(
  String at,
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) {
  if (measureParent(children, ownCodePoints: ownCodePoints) == null) {
    throw overTreeLimitsAt(at, children, ownCodePoints: ownCodePoints);
  }
}

/// The refusal, at the JSON Pointer [at], of a node over [children] that
/// passes one of [BoundedTree]'s limits.
FormatException overTreeLimitsAt(
  String at,
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) => FormatException(
  '${overTreeLimits(children, ownCodePoints: ownCodePoints)}, at: $at',
);

/// The error for a node over [children], named [name], that could not be
/// built: over [cap] when there are more than [cap] children, and otherwise
/// the limit of [BoundedTree]'s that it passes.
ArgumentError overLimit(
  List<BoundedTree> children,
  int cap,
  String name, {
  int ownCodePoints = 0,
}) => children.length > cap
    ? ArgumentError.value(children.length, name, 'is over $cap')
    : ArgumentError(
        overTreeLimits(children, ownCodePoints: ownCodePoints),
        name,
      );

/// The code points of text in [keys], which a record holds itself.
int codePointsOfKeys(Iterable<String> keys) {
  var count = 0;
  for (final key in keys) {
    count += key.runes.length;
  }
  return count;
}

/// Refuses a node at the JSON Pointer [at] that would sit past
/// [BoundedTree.maxDepth]. A reader counts [levelsLeft] down from
/// [BoundedTree.maxDepth] as it descends, so it refuses on the way down and
/// its own recursion never goes deeper than the limit.
void refuseIfTooDeep(int levelsLeft, String at) {
  if (levelsLeft < 1) {
    throw FormatException(
      'nests deeper than ${BoundedTree.maxDepth} levels, at: $at',
    );
  }
}
