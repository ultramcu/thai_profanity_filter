/// How offensive a matched term is.
///
/// The values are ordered from mildest to strongest, so their [Enum.index]
/// can be compared directly:
///
/// ```dart
/// if (match.severity.index >= Severity.moderate.index) { /* ... */ }
/// ```
///
/// Use [atLeast] for a readable threshold check.
enum Severity {
  /// Informal or rude, but rarely something a filter must remove on its own —
  /// e.g. the casual pronouns กู / มึง. Often allowed in chat.
  mild,

  /// Clearly vulgar language that most products want to censor.
  moderate,

  /// Strongly offensive or explicit language.
  severe;

  /// Whether this severity is at least as strong as [other]
  /// (i.e. `index >= other.index`).
  bool atLeast(Severity other) => index >= other.index;
}
