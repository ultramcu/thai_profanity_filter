// Blind tests (author B) for thai_profanity_filter.
//
// Written from the SPEC only, without reading the implementation files
// (filter.dart, normalizer.dart, wordlist.dart). Covers evasion handling,
// config options, edge cases, and idempotence/safety.

import 'package:thai_profanity_filter/thai_profanity_filter.dart';
import 'package:test/test.dart';

void main() {
  group('evasion (detectEvasion: true, the default)', () {
    final filter = ThaiProfanityFilter();

    test('collapses repeated trailing chars', () {
      expect(filter.hasProfanity('เหี้ยยยยย'), isTrue);
      expect(filter.hasProfanity('ควยยย'), isTrue);
    });

    test('joins single-space-separated chars', () {
      expect(filter.hasProfanity('ค ว ย'), isTrue);
      expect(filter.hasProfanity('เ ห ี ้ ย'), isTrue);
    });

    test('strips zero-width chars inserted inside a bad word', () {
      // ZERO WIDTH SPACE (U+200B) and ZERO WIDTH JOINER (U+200D)
      const evaded = 'ค​ว‍ย';
      expect(filter.hasProfanity(evaded), isTrue);
    });

    test('a clean sentence with normal spaces stays clean', () {
      expect(filter.isClean('สวัสดี ครับ ผม สบาย ดี'), isTrue);
      expect(filter.hasProfanity('สวัสดี ครับ ผม สบาย ดี'), isFalse);
    });
  });

  group('evasion OFF (detectEvasion: false)', () {
    final filter = ThaiProfanityFilter(detectEvasion: false);

    test('spaced bad word is not joined', () {
      expect(filter.hasProfanity('ค ว ย'), isFalse);
    });

    test('repeated chars are not collapsed', () {
      // Use a doubled *interior* char (ว → วว) so that a match is only
      // possible if repeats are collapsed. (The SPEC example 'เหี้ยยยย'
      // contains the literal base word 'เหี้ย' as a prefix, so a plain
      // substring match flags it even with evasion off — that is correct
      // behavior, not a collapse, so it is unsuitable for this assertion.)
      expect(filter.hasProfanity('คววย'), isFalse);
    });

    test('exact bad word is still matched', () {
      expect(filter.hasProfanity('ควย'), isTrue);
    });
  });

  group('config: removeWords', () {
    final filter = ThaiProfanityFilter(removeWords: {'กู'});

    test('removed word is now clean', () {
      expect(filter.isClean('กู'), isTrue);
    });

    test('other default words still flagged', () {
      expect(filter.hasProfanity('ควย'), isTrue);
    });
  });

  group('config: extraWords', () {
    test('adds a new word with the given severity', () {
      final filter = ThaiProfanityFilter(extraWords: {'บักหำ': Severity.mild});
      expect(filter.hasProfanity('บักหำ'), isTrue);
      expect(filter.severityOf('บักหำ'), Severity.mild);
    });

    test('overrides the severity of a default word', () {
      final filter = ThaiProfanityFilter(extraWords: {'ควย': Severity.severe});
      expect(filter.severityOf('ควย'), Severity.severe);
    });
  });

  group('config: allowList', () {
    // ระยำกิจ is a (hypothetical) clean word that contains the bad
    // substring ระยำ; it must NOT be flagged, while bare ระยำ still is.
    final filter = ThaiProfanityFilter(allowList: {'ระยำกิจ'});

    test('allow-listed word is clean', () {
      expect(filter.isClean('ระยำกิจ'), isTrue);
    });

    test('the underlying bad word still flagged', () {
      expect(filter.hasProfanity('ระยำ'), isTrue);
    });
  });

  group('edge cases', () {
    final filter = ThaiProfanityFilter();

    test('empty string is clean with no matches', () {
      expect(filter.isClean(''), isTrue);
      expect(filter.hasProfanity(''), isFalse);
      expect(filter.findMatches(''), isEmpty);
      expect(filter.severityOf(''), isNull);
    });

    test('whitespace-only string is clean', () {
      expect(filter.isClean('   \t\n  '), isTrue);
      expect(filter.findMatches('   \t\n  '), isEmpty);
    });

    test('very long clean text stays clean', () {
      final long = List.filled(5000, 'สวัสดี ครับ ').join();
      expect(filter.isClean(long), isTrue);
      expect(filter.findMatches(long), isEmpty);
    });

    test('emoji + English mixed clean text stays clean', () {
      expect(filter.isClean('hello 😀 ครับ'), isTrue);
      expect(filter.hasProfanity('hello 😀 ครับ'), isFalse);
    });

    test('bad word at the very start has correct position', () {
      const text = 'ควยอะไร';
      final matches = filter.findMatches(text);
      expect(matches, isNotEmpty);
      final first = matches.first;
      expect(first.start, 0);
      expect(text.substring(first.start, first.end), 'ควย');
    });

    test('bad word at the very end has correct position', () {
      const text = 'อะไร ควย';
      final matches = filter.findMatches(text);
      expect(matches, isNotEmpty);
      final last = matches.last;
      expect(last.end, text.length);
      expect(text.substring(last.start, last.end), 'ควย');
    });

    test('censor of an evaded (spaced) form removes the bad word', () {
      const text = 'ค ว ย';
      final out = filter.censor(text);
      // The joined offending word must be gone from the output.
      expect(out.contains('ควย'), isFalse);
      // Default preserveLength keeps the original length.
      expect(out.length, text.length);
    });

    test('censor masks bad span but keeps surrounding clean text', () {
      const text = 'ไอ้ควยจริง';
      final out = filter.censor(text);
      expect(out.contains('ควย'), isFalse);
      expect(out.startsWith('ไอ้'), isTrue);
      expect(out.endsWith('จริง'), isTrue);
      expect(out.length, text.length);
    });

    test('censor with a custom mask char and preserveLength', () {
      const text = 'ไอ้ควย';
      final out = filter.censor(text, maskChar: '#');
      expect(out.contains('ควย'), isFalse);
      expect(out.contains('#'), isTrue);
      expect(out.length, text.length);
    });

    test('censor of clean text is unchanged', () {
      const text = 'สวัสดี ครับ';
      expect(filter.censor(text), text);
    });
  });

  group('idempotence and safety', () {
    final filter = ThaiProfanityFilter();

    test('findMatches on clean text returns empty', () {
      expect(filter.findMatches('สวัสดี ครับ'), isEmpty);
    });

    test('calling methods twice gives the same result', () {
      const text = 'ไอ้ควย';
      expect(filter.hasProfanity(text), filter.hasProfanity(text));
      expect(filter.censor(text), filter.censor(text));
      expect(filter.findMatches(text), filter.findMatches(text));
      expect(filter.severityOf(text), filter.severityOf(text));
    });
  });

  group('minSeverity threshold', () {
    test('mild words ignored when minSeverity is moderate', () {
      final filter = ThaiProfanityFilter(minSeverity: Severity.moderate);
      // กู / มึง are mild by default → should not be flagged at this threshold.
      expect(filter.hasProfanity('กู'), isFalse);
      // ควย is moderate → still flagged.
      expect(filter.hasProfanity('ควย'), isTrue);
    });
  });
}
