# Changelog

## 0.1.0

Initial release.

- `ThaiProfanityFilter` with `hasProfanity`, `isClean`, `severityOf`,
  `findMatches`, and `censor`.
- Three `Severity` tiers (mild / moderate / severe) with a configurable
  `minSeverity` threshold.
- Evasion handling: repeated-character collapsing, spaced-letter joining, and
  zero-width-character stripping (toggle with `detectEvasion`).
- Bundled starter Thai word list plus a false-positive allow-list, both fully
  extendable via `extraWords`, `removeWords`, and `allowList`.
- Match positions reported as indices into the original input string.
- Pure Dart, no dependencies.
