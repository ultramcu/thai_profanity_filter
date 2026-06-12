/// Thai-aware profanity filter for pure Dart.
///
/// Detect, score, and censor Thai bad words with built-in handling for common
/// evasion tricks — inserted spaces (`ค ว ย`), repeated characters
/// (`เหี้ยยยย`), and zero-width characters — plus a false-positive allow-list
/// so clean words like `หีบ` are never flagged just because they contain a
/// bad substring. Dependency-free.
///
/// The main entry point is [ThaiProfanityFilter]:
///
/// ```dart
/// import 'package:thai_profanity_filter/thai_profanity_filter.dart';
///
/// final filter = ThaiProfanityFilter(minSeverity: Severity.moderate);
/// filter.hasProfanity('ไอ้ควย');   // true
/// filter.censor('ไอ้ควย');          // 'ไอ้***'
/// filter.findMatches('ไอ้ควย');     // [ProfanityMatch(word: ควย, ...)]
/// ```
library;

export 'src/filter.dart';
export 'src/match.dart';
export 'src/severity.dart';
