import 'match.dart';
import 'normalizer.dart';
import 'severity.dart';
import 'wordlist.dart';

/// Detects, scores, and censors Thai profanity in text.
///
/// The filter normalizes input first (stripping zero-width characters always,
/// and optionally collapsing repeated characters / removing inserted spaces
/// when [detectEvasion] is on) so that common evasion tricks like `ค ว ย`,
/// `เหี้ยยยย`, or zero-width-joined words are still caught. Matches are reported
/// in **original** string coordinates so they can be used to highlight or
/// censor the source text directly.
///
/// ```dart
/// final filter = ThaiProfanityFilter();
/// filter.hasProfanity('ไอ้ควย');        // true
/// filter.isClean('หีบใบใหญ่');           // true (allow-listed)
/// filter.censor('ไอ้ควย');               // 'ไอ้***'
/// ```
class ThaiProfanityFilter {
  /// Creates a filter.
  ///
  /// - [extraWords] are added on top of (and override) the built-in bad-word
  ///   list.
  /// - [removeWords] unblock specific built-in words (e.g. allow `กู`).
  /// - [allowList] are extra clean words that should never be flagged even when
  ///   they contain a bad substring; merged with the built-in allow-list.
  /// - [minSeverity] ignores any match weaker than the given level.
  /// - [detectEvasion] toggles the normalizer's space-removal and
  ///   repeat-collapsing (zero-width stripping is always on).
  ThaiProfanityFilter({
    Map<String, Severity> extraWords = const {},
    Set<String> removeWords = const {},
    Set<String> allowList = const {},
    this.minSeverity = Severity.mild,
    this.detectEvasion = true,
  }) : _normalizer = Normalizer(
          stripZeroWidth: true,
          collapseRepeats: detectEvasion,
          deSpace: detectEvasion,
        ) {
    final words = <String, Severity>{};
    for (final entry in defaultBadWords.entries) {
      if (removeWords.contains(entry.key)) continue;
      words[entry.key] = entry.value;
    }
    for (final entry in extraWords.entries) {
      words[entry.key] = entry.value;
    }
    // Drop empty keys defensively; an empty needle would "match" everywhere.
    words.remove('');
    _words = Map.unmodifiable(words);

    final allow = <String>{...defaultAllowList, ...allowList};
    allow.remove('');
    _allowList = Set.unmodifiable(allow);
  }

  /// Lowest severity that counts as a hit; weaker matches are ignored.
  final Severity minSeverity;

  /// Whether evasion handling (de-spacing + repeat collapsing) is enabled.
  final bool detectEvasion;

  final Normalizer _normalizer;
  late final Map<String, Severity> _words;
  late final Set<String> _allowList;

  /// Whether [text] contains any profanity at or above [minSeverity].
  bool hasProfanity(String text) => findMatches(text).isNotEmpty;

  /// Whether [text] is free of profanity at or above [minSeverity].
  bool isClean(String text) => !hasProfanity(text);

  /// The strongest severity found in [text], or `null` if it is clean.
  Severity? severityOf(String text) {
    Severity? worst;
    for (final m in findMatches(text)) {
      if (worst == null || m.severity.index > worst.index) {
        worst = m.severity;
      }
    }
    return worst;
  }

  /// All profanity occurrences in [text], in original-string coordinates,
  /// sorted by [ProfanityMatch.start], non-overlapping (longest match wins).
  List<ProfanityMatch> findMatches(String text) {
    if (text.isEmpty || _words.isEmpty) return const [];

    final norm = _normalizer.normalize(text);
    final normText = norm.text;
    final sourceIndex = norm.sourceIndex;
    if (normText.isEmpty) return const [];

    // Spans (in normalized coordinates) covered by an allow-list word.
    final allowSpans = <_Span>[];
    for (final clean in _allowList) {
      if (clean.isEmpty) continue;
      var from = 0;
      while (true) {
        final i = normText.indexOf(clean, from);
        if (i < 0) break;
        allowSpans.add(_Span(i, i + clean.length));
        from = i + 1;
      }
    }

    // Collect every bad-word hit in normalized coordinates.
    final hits = <_Hit>[];
    for (final entry in _words.entries) {
      final word = entry.key;
      final severity = entry.value;
      if (!severity.atLeast(minSeverity)) continue;
      var from = 0;
      while (true) {
        final ns = normText.indexOf(word, from);
        if (ns < 0) break;
        final ne = ns + word.length;
        from = ns + 1;
        // Allow-list guard: skip hits fully inside an allow-listed span.
        if (_coveredByAllow(ns, ne, allowSpans)) continue;
        hits.add(_Hit(word, ns, ne, severity));
      }
    }
    if (hits.isEmpty) return const [];

    // Dedupe/overlap resolution on NORMALIZED spans: prefer the longest match,
    // then the earliest start. Greedily pick non-overlapping winners.
    hits.sort((a, b) {
      final lenA = a.ne - a.ns;
      final lenB = b.ne - b.ns;
      if (lenA != lenB) return lenB - lenA; // longer first
      if (a.ns != b.ns) return a.ns - b.ns; // earlier first
      return a.ne - b.ne;
    });

    final chosen = <_Hit>[];
    for (final hit in hits) {
      var overlaps = false;
      for (final c in chosen) {
        if (hit.ns < c.ne && c.ns < hit.ne) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) chosen.add(hit);
    }

    // Map normalized spans to original coordinates and build matches.
    final matches = <ProfanityMatch>[];
    for (final hit in chosen) {
      final start = sourceIndex[hit.ns];
      final end = sourceIndex[hit.ne];
      matches.add(ProfanityMatch(
        word: hit.word,
        start: start,
        end: end,
        severity: hit.severity,
      ));
    }
    matches
        .sort((a, b) => a.start != b.start ? a.start - b.start : a.end - b.end);
    return matches;
  }

  /// Returns [text] with every matched span replaced by [maskChar].
  ///
  /// When [preserveLength] is true the mask repeats to cover the original
  /// span's length; otherwise a fixed short mask (three characters) is used.
  /// All non-matched content — including spacing and punctuation — is kept
  /// verbatim.
  String censor(String text,
      {String maskChar = '*', bool preserveLength = true}) {
    final matches = findMatches(text);
    if (matches.isEmpty) return text;

    final buffer = StringBuffer();
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        buffer.write(text.substring(cursor, m.start));
      }
      final span = m.end - m.start;
      final count = preserveLength ? span : 3;
      buffer.write(maskChar * count);
      cursor = m.end;
    }
    if (cursor < text.length) {
      buffer.write(text.substring(cursor));
    }
    return buffer.toString();
  }

  bool _coveredByAllow(int ns, int ne, List<_Span> allowSpans) {
    for (final span in allowSpans) {
      if (span.start <= ns && ne <= span.end) return true;
    }
    return false;
  }
}

class _Span {
  const _Span(this.start, this.end);
  final int start;
  final int end;
}

class _Hit {
  const _Hit(this.word, this.ns, this.ne, this.severity);
  final String word;
  final int ns;
  final int ne;
  final Severity severity;
}
