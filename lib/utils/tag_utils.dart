/// Tag helpers shared by the record editor.
library;

/// Maximum number of tags a single record may carry.
const int kMaxTagsPerRecord = 10;
const int kMaxTagLength = 40;

/// Canonical comparison/display key; stored legacy text is left unchanged.
String tagKey(String tag) => tag.trim().replaceFirst(RegExp(r'^#+'), '');

/// Normalises raw tag input into the list that should be stored.
///
/// Splits on the separators people actually type — ASCII comma, Chinese comma,
/// ideographic comma, semicolon and whitespace — then trims, drops empties and
/// duplicates, and stops at [max]. [existing] is never mutated.
List<String> normalizeTags(
  String raw, {
  List<String> existing = const [],
  int max = kMaxTagsPerRecord,
}) {
  final next = List<String>.from(existing);
  final seen = existing.map(tagKey).toSet();
  for (final part in raw.split(RegExp(r'[,，、;；\s]+'))) {
    final tag = tagKey(part);
    if (tag.isEmpty) continue;
    if (next.length >= max) break;
    if (seen.add(tag)) next.add(tag);
  }
  return next;
}

/// Whether normalizing [raw] would exceed the remaining tag capacity.
bool hasTagCapacityOverflow(
  List<String> existing,
  String raw, {
  int max = kMaxTagsPerRecord,
}) {
  final normalized = normalizeTags(raw, existing: existing, max: max + 1);
  return normalized.length > max;
}

/// Case-insensitive search allowing users to include an optional leading #.
bool tagMatchesSearch(String tag, String query) {
  final normalizedQuery = tagKey(query);
  if (normalizedQuery.isEmpty) return false;
  final normalizedTag = tagKey(tag);
  return normalizedTag.toLowerCase().contains(normalizedQuery.toLowerCase());
}

/// Merges text still present in the editor into the committed tags.
List<String> mergeTagDraft(List<String> existing, String draft) {
  return normalizeTags(draft, existing: existing);
}

/// Returns the book used to scope tag suggestions, or null when unavailable.
String? resolveTagBookId(String? editedBookId, String currentBookId) {
  final bookId = editedBookId ?? currentBookId;
  return bookId.isEmpty ? null : bookId;
}

/// Adds a quick suggestion while leaving any editor draft untouched.
List<String> addTagSuggestion(List<String> existing, String suggestion) {
  final tag = tagKey(suggestion);
  if (tag.isEmpty ||
      existing.length >= kMaxTagsPerRecord ||
      existing.any((value) => tagKey(value) == tag)) {
    return List.of(existing);
  }
  return [...existing, tag];
}

/// Collects tags from rows ordered by recency, stopping at [maxResults].
List<String> collectRecentTags(
  List<Map<String, dynamic>> rows, {
  List<String> existing = const [],
  int maxResults = 8,
}) {
  final seen = existing.map(tagKey).toSet();
  final tags = List<String>.from(existing);
  for (final row in rows) {
    final raw = row['tags'] as String?;
    if (raw == null || raw.isEmpty) continue;
    for (final value in raw.split(',')) {
      final tag = tagKey(value);
      if (tag.isEmpty || !seen.add(tag)) continue;
      tags.add(tag);
      if (tags.length >= maxResults) return tags;
    }
  }
  return tags;
}

/// Reads recent tag rows in pages until enough distinct tags are available.
Future<List<String>> fetchRecentTags({
  required Future<List<Map<String, dynamic>>> Function(int offset, int limit)
      fetchPage,
  int batchSize = 50,
  int maxResults = 18,
}) async {
  final tags = <String>[];
  var offset = 0;
  while (tags.length < maxResults) {
    final rows = await fetchPage(offset, batchSize);
    if (rows.isEmpty) break;
    final collected = collectRecentTags(
      rows,
      existing: tags,
      maxResults: maxResults,
    );
    tags
      ..clear()
      ..addAll(collected);
    offset += rows.length;
    if (rows.length < batchSize) break;
  }
  return tags;
}
