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
///
/// A size can be worked out without building the tree, from the sizes of
/// its parts, and can be past [BoundedTree]'s limits, so a caller can say by
/// how much. Each count stops at [ceiling], so sizes multiplied through many
/// levels of copies never overflow.
final class TreeSize {
  const TreeSize._(this.nodeCount, this.depth, this.codePointCount);

  /// The most any count in a size reaches: 2^50, far past every limit of
  /// [BoundedTree]'s and exact as a double on the web.
  static const ceiling = 1125899906842624;

  /// The size of a [WholeNumber]: one node and no text.
  static const wholeNumber = TreeSize._(1, 1, 0);

  /// The size of a [Boolean]: one node and no text.
  static const boolean = TreeSize._(1, 1, 0);

  /// The size of [tree].
  factory TreeSize.of(BoundedTree tree) =>
      _counted(tree.nodeCount, tree.depth, tree.codePointCount);

  /// The size of a [Text] of [codePointCount] code points: one node holding
  /// that text. An [ArgumentError] when [codePointCount] is negative.
  factory TreeSize.text(int codePointCount) =>
      _counted(1, 1, _notNegative(codePointCount, 'codePointCount'));

  /// The size of a node over [children] that holds [ownCodePoints] code
  /// points of text itself, such as its record keys. With no children it is
  /// one level deep, as an empty list is. An [ArgumentError] when
  /// [ownCodePoints] is negative.
  factory TreeSize.parentOf(
    Iterable<TreeSize> children, {
    int ownCodePoints = 0,
  }) {
    var nodeCount = 1;
    var deepestChild = 0;
    var codePointCount = _notNegative(ownCodePoints, 'ownCodePoints');
    for (final child in children) {
      nodeCount = _sum(nodeCount, child.nodeCount);
      codePointCount = _sum(codePointCount, child.codePointCount);
      if (child.depth > deepestChild) deepestChild = child.depth;
    }
    return _counted(nodeCount, deepestChild + 1, codePointCount);
  }

  /// The size of a node over [count] children each of size [child], without
  /// listing them, holding [ownCodePoints] code points of text itself. With
  /// a [count] of 0 it is one level deep and [child] adds nothing. An
  /// [ArgumentError] when [count] or [ownCodePoints] is negative.
  factory TreeSize.parentOfCopies(
    int count,
    TreeSize child, {
    int ownCodePoints = 0,
  }) {
    _notNegative(count, 'count');
    _notNegative(ownCodePoints, 'ownCodePoints');
    if (count == 0) return _counted(1, 1, ownCodePoints);
    return _counted(
      _sum(1, _product(count, child.nodeCount)),
      child.depth + 1,
      _sum(ownCodePoints, _product(count, child.codePointCount)),
    );
  }

  static TreeSize _counted(int nodeCount, int depth, int codePointCount) =>
      TreeSize._(_capped(nodeCount), _capped(depth), _capped(codePointCount));

  static int _notNegative(int n, String name) =>
      n < 0 ? throw ArgumentError.value(n, name, 'is negative') : n;

  static int _capped(int n) => n > ceiling ? ceiling : n;

  // Both are at most [ceiling], so their sum fits before it is capped.
  static int _sum(int a, int b) => _capped(a + b);

  static int _product(int count, int n) =>
      n > ceiling ~/ count ? ceiling : count * n;

  /// How many nodes the tree holds, counting its root.
  final int nodeCount;

  /// How many levels the tree nests, 1 when it has no children.
  final int depth;

  /// How many code points of text the tree holds.
  final int codePointCount;

  /// Which of [BoundedTree]'s limits this size passes, in the words a
  /// refusal uses, or null when it is within all of them.
  String? get limitPassed {
    if (depth > BoundedTree.maxDepth) {
      return 'nests deeper than ${BoundedTree.maxDepth} levels';
    }
    if (nodeCount > BoundedTree.maxNodes) {
      return 'holds more than ${BoundedTree.maxNodes} nodes';
    }
    if (codePointCount > BoundedTree.maxCodePoints) {
      return 'holds more than ${BoundedTree.maxCodePoints} code points of text';
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TreeSize &&
      other.nodeCount == nodeCount &&
      other.depth == depth &&
      other.codePointCount == codePointCount;

  @override
  int get hashCode => Object.hash(nodeCount, depth, codePointCount);

  @override
  String toString() =>
      'TreeSize(nodeCount: $nodeCount, depth: $depth, '
      'codePointCount: $codePointCount)';
}

TreeSize _sizeOver(Iterable<BoundedTree> children, int ownCodePoints) =>
    TreeSize.parentOf(children.map(TreeSize.of), ownCodePoints: ownCodePoints);

/// The size of a node over [children] that holds [ownCodePoints] code points
/// of text itself, such as its record keys, or null when it is past one of
/// [BoundedTree]'s limits.
TreeSize? measureParent(
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) {
  final size = _sizeOver(children, ownCodePoints);
  return size.limitPassed == null ? size : null;
}

/// Which of [BoundedTree]'s limits a node over [children] passes, for a
/// refusal when [measureParent] gave null for the same arguments.
String overTreeLimits(
  Iterable<BoundedTree> children, {
  int ownCodePoints = 0,
}) =>
    _sizeOver(children, ownCodePoints).limitPassed ??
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
