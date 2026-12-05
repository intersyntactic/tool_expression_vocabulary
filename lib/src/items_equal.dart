/// Whether [a] and [b] hold equal items in the same order.
///
/// A Dart `List`'s own `==` compares identity, not contents.
bool itemsEqual<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
