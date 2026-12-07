/// [key] as one JSON Pointer reference token: `~` becomes `~0`, then `/`
/// becomes `~1`.
String pointerToken(String key) =>
    key.replaceAll('~', '~0').replaceAll('/', '~1');
