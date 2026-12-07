/// A tree of values or expressions, which can't be built past [maxNodes]
/// nodes or [maxDepth] levels.
abstract interface class BoundedTree {
  /// The most nodes one tree holds, counting its root.
  static const maxNodes = 10000;

  /// The most levels one tree nests, a tree with no children being 1.
  static const maxDepth = 32;

  /// How many nodes this tree holds, counting itself.
  int get nodeCount;

  /// How many levels this tree nests, 1 when it has no children.
  int get depth;
}

/// What a refusal says when a tree would pass [BoundedTree]'s limits.
const overTreeLimits =
    'more than ${BoundedTree.maxNodes} nodes or '
    '${BoundedTree.maxDepth} levels';

/// The node count and depth of a node over [children], or null when either
/// is past its limit.
({int nodeCount, int depth})? measureParent(Iterable<BoundedTree> children) {
  var nodeCount = 1;
  var deepestChild = 0;
  for (final child in children) {
    nodeCount += child.nodeCount;
    if (child.depth > deepestChild) deepestChild = child.depth;
  }
  final depth = deepestChild + 1;
  return nodeCount <= BoundedTree.maxNodes && depth <= BoundedTree.maxDepth
      ? (nodeCount: nodeCount, depth: depth)
      : null;
}
