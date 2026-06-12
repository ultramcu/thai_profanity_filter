import 'severity.dart';

/// A single profanity occurrence found in the analysed text.
///
/// [start] and [end] are indices into the **original** input string passed to
/// the filter (not the internally normalized form), so they can be used
/// directly to highlight or slice the source text. [end] is exclusive, so the
/// matched span is `text.substring(start, end)`.
class ProfanityMatch {
  /// The canonical profane word (the list entry) that this occurrence matched.
  final String word;

  /// Start index (inclusive) of the match in the original input string.
  final int start;

  /// End index (exclusive) of the match in the original input string.
  final int end;

  /// How offensive [word] is.
  final Severity severity;

  const ProfanityMatch({
    required this.word,
    required this.start,
    required this.end,
    required this.severity,
  });

  @override
  bool operator ==(Object other) =>
      other is ProfanityMatch &&
      other.word == word &&
      other.start == start &&
      other.end == end &&
      other.severity == severity;

  @override
  int get hashCode => Object.hash(word, start, end, severity);

  @override
  String toString() =>
      'ProfanityMatch(word: $word, start: $start, end: $end, severity: $severity)';
}
