/// Deep-copy utilities for plain JSON-like [Map] and [List] structures.
Map<String, dynamic> deepCopyMap(Map<dynamic, dynamic> src) => <String, dynamic>{
      for (final entry in src.entries)
        entry.key.toString(): deepCopy(entry.value),
    };

/// Recursively copies [Map] and [List] containers so callers can mutate
/// returned catalog/lesson/state structures without aliasing shared data.
dynamic deepCopy(dynamic value) {
  if (value is Map) return deepCopyMap(value);
  if (value is List) return <dynamic>[for (final item in value) deepCopy(item)];
  return value;
}
