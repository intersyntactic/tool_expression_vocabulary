/// Whether [a] and [b] hold equal values under the same keys, in any order.
bool entriesEqual<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (!b.containsKey(key) || b[key] != value) return false;
  }
  return true;
}

/// A hash of [entries] that ignores their order, to go with [entriesEqual].
int entriesHash<K, V>(Map<K, V> entries) => Object.hashAllUnordered(
  entries.entries.map((e) => Object.hash(e.key, e.value)),
);
