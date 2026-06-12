/// The result of running [Normalizer.normalize] over a string.
///
/// It carries both the cleaned-up [text] that the matcher should search, and a
/// [sourceIndex] table that maps every position in [text] back to a position in
/// the *original* input. This lets a caller find a match in the normalized form
/// and still report the span in terms of the original string the user typed.
///
/// ### The [sourceIndex] contract
///
/// * `sourceIndex.length == text.length + 1`.
/// * For `0 <= i < text.length`, `sourceIndex[i]` is the index in the original
///   input of the source character that produced normalized character `i`.
/// * `sourceIndex[text.length] == original.length`. The extra trailing entry
///   means an *exclusive* end index `j` in the normalized string maps cleanly
///   to `sourceIndex[j]` in the original string, even when `j == text.length`.
///
/// Because of this, a normalized match spanning `[start, end)` (end exclusive)
/// corresponds to the original span
/// `[sourceIndex[start], sourceIndex[end])`.
///
/// ```dart
/// final n = const Normalizer().normalize('ค ว ย');
/// // n.text == 'ควย'
/// // A match over n.text[0..3] maps to original
/// // [n.sourceIndex[0], n.sourceIndex[3]) == [0, 5).
/// ```
class NormalizedText {
  /// The normalized string the matcher should search.
  final String text;

  /// Map from each normalized character index back to the original input index.
  ///
  /// Has length `text.length + 1`; see the class doc for the exact contract.
  final List<int> sourceIndex;

  /// Creates a [NormalizedText]. Callers normally obtain one from
  /// [Normalizer.normalize] rather than constructing it directly.
  const NormalizedText(this.text, this.sourceIndex);
}

/// Prepares text for profanity matching while preserving the ability to map
/// results back to the original string.
///
/// Three independent, individually toggleable transforms run in a single pass,
/// in this conceptual order per character:
///
/// 1. **[stripZeroWidth]** — drop zero-width / invisible characters that are
///    commonly inserted to slip a bad word past a naive filter
///    (e.g. `ค​วย`).
/// 2. **[deSpace]** — drop whitespace, so spaced-out evasions like `ค ว ย`
///    collapse to `ควย`.
/// 3. **[collapseRepeats]** — collapse a run of the same code unit to a single
///    instance, so stretched words like `เหี้ยยยย` collapse to `เหี้ย`.
///
/// Every transform keeps [NormalizedText.sourceIndex] correct, so the matcher
/// can always recover original-string offsets.
///
/// All processing is done in terms of Dart UTF-16 code units (`String` indices),
/// which is exactly what [String.substring] consumes. Thai text lives entirely
/// in the Basic Multilingual Plane, so every Thai character is a single code
/// unit and the mapping stays one index per character. Astral characters
/// (e.g. emoji) are two code units; they are passed through unchanged, and each
/// of their two code units gets its own (correct) source index.
class Normalizer {
  /// Creates a normalizer. By default every evasion-handling transform is on.
  const Normalizer({
    this.stripZeroWidth = true,
    this.collapseRepeats = true,
    this.deSpace = true,
  });

  /// Whether to drop zero-width / invisible characters (see class doc).
  final bool stripZeroWidth;

  /// Whether to collapse runs of an identical code unit to a single instance.
  ///
  /// The kept character maps to the **first** original index of the run.
  final bool collapseRepeats;

  /// Whether to drop whitespace characters.
  ///
  /// This is deliberate evasion handling: removing spaces turns `ค ว ย` into
  /// the flaggable `ควย`. The trade-off is that, in rare cases, it can join two
  /// otherwise-clean adjacent words into a sequence that happens to contain a
  /// bad substring. That behaviour is entirely gated by this flag, so callers
  /// who cannot accept the trade-off can disable it.
  final bool deSpace;

  /// Code units that [stripZeroWidth] removes.
  ///
  /// * `U+200B` ZERO WIDTH SPACE
  /// * `U+200C` ZERO WIDTH NON-JOINER
  /// * `U+200D` ZERO WIDTH JOINER
  /// * `U+2060` WORD JOINER
  /// * `U+FEFF` ZERO WIDTH NO-BREAK SPACE / BOM
  /// * `U+00AD` SOFT HYPHEN
  static const Set<int> _zeroWidth = <int>{
    0x200B,
    0x200C,
    0x200D,
    0x2060,
    0xFEFF,
    0x00AD,
  };

  /// Whether [unit] is a whitespace code unit removed by [deSpace].
  ///
  /// Covers the common ASCII whitespace plus a few Unicode space separators
  /// often used in evasion (NBSP, ideographic space, the general-punctuation
  /// space range, and the line/paragraph separators).
  static bool _isWhitespace(int unit) {
    switch (unit) {
      case 0x09: // tab
      case 0x0A: // line feed
      case 0x0B: // vertical tab
      case 0x0C: // form feed
      case 0x0D: // carriage return
      case 0x20: // space
      case 0x85: // next line
      case 0xA0: // no-break space
      case 0x1680: // ogham space mark
      case 0x2028: // line separator
      case 0x2029: // paragraph separator
      case 0x202F: // narrow no-break space
      case 0x205F: // medium mathematical space
      case 0x3000: // ideographic space
        return true;
      default:
        // U+2000..U+200A: en quad through hair space.
        return unit >= 0x2000 && unit <= 0x200A;
    }
  }

  /// Normalizes [input] and returns the cleaned text plus its source-index map.
  ///
  /// The returned [NormalizedText] always satisfies the index contract
  /// documented on that class, regardless of which transforms are enabled. If
  /// every transform is disabled, the result is [input] unchanged with the
  /// identity index map.
  NormalizedText normalize(String input) {
    final buffer = StringBuffer();
    final sourceIndex = <int>[];

    // Tracks the last *kept* code unit and whether one exists, so
    // collapseRepeats can compare against it. We compare against the value we
    // actually appended (post strip/space), which is exactly the stream that
    // forms `text`.
    var hasPrevious = false;
    var previousUnit = 0;

    for (var i = 0; i < input.length; i++) {
      final unit = input.codeUnitAt(i);

      if (stripZeroWidth && _zeroWidth.contains(unit)) {
        continue;
      }
      if (deSpace && _isWhitespace(unit)) {
        continue;
      }
      if (collapseRepeats && hasPrevious && unit == previousUnit) {
        // Same code unit as the previously kept one: drop it, keeping the
        // first occurrence's source index (already recorded).
        continue;
      }

      buffer.writeCharCode(unit);
      sourceIndex.add(i);
      hasPrevious = true;
      previousUnit = unit;
    }

    // Trailing entry so an exclusive end at text.length maps to original.length.
    sourceIndex.add(input.length);

    return NormalizedText(buffer.toString(), sourceIndex);
  }
}
