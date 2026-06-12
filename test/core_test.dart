// Blind spec tests (author A) for thai_profanity_filter.
//
// Written purely from the package SPEC and the stable public contracts in
// lib/src/severity.dart and lib/src/match.dart. The implementation files
// (filter.dart / normalizer.dart / wordlist.dart) were NOT consulted.
//
// Guaranteed default word list entries relied on by these tests:
//   mild     = กู, มึง
//   moderate = ควย, หี, สัส, ระยำ
//   severe   = เย็ด, เหี้ย
// Guaranteed allow-list entry: หีบ (clean, contains หี).
import 'package:test/test.dart';
import 'package:thai_profanity_filter/thai_profanity_filter.dart';

void main() {
  group('basic detection', () {
    final f = ThaiProfanityFilter();

    test('hasProfanity detects a bad word inside a phrase', () {
      expect(f.hasProfanity('ไอ้ควย'), isTrue);
    });

    test('isClean true for an innocuous sentence', () {
      expect(f.isClean('สวัสดีครับ ยินดีต้อนรับ'), isTrue);
      expect(f.hasProfanity('สวัสดีครับ ยินดีต้อนรับ'), isFalse);
    });

    test('empty string is clean', () {
      expect(f.isClean(''), isTrue);
      expect(f.hasProfanity(''), isFalse);
      expect(f.findMatches(''), isEmpty);
      expect(f.severityOf(''), isNull);
    });

    test('hasProfanity and isClean are exact complements', () {
      const samples = [
        'ไอ้ควย',
        'สวัสดีครับ ยินดีต้อนรับ',
        '',
        'หีบใบใหญ่',
        'มึงกับกู',
      ];
      for (final s in samples) {
        expect(f.hasProfanity(s), equals(!f.isClean(s)),
            reason: 'hasProfanity must be the negation of isClean for "$s"');
      }
    });
  });

  group('false-positive guard (allow-list)', () {
    final f = ThaiProfanityFilter();

    test('หีบใบใหญ่ is NOT flagged (หีบ is allow-listed)', () {
      expect(f.hasProfanity('หีบใบใหญ่'), isFalse);
      expect(f.isClean('หีบใบใหญ่'), isTrue);
    });

    test('เปิดหีบสมบัติ yields no matches', () {
      expect(f.findMatches('เปิดหีบสมบัติ'), isEmpty);
    });

    test('mixed sentence: exactly ONE match (ควย), not หี-in-หีบ', () {
      const text = 'มันคือหีบ ไม่ใช่ควย';
      final matches = f.findMatches(text);
      expect(matches, hasLength(1),
          reason:
              'only the real bad word ควย should match; หี inside หีบ is allow-listed');
      final m = matches.single;
      expect(m.word, equals('ควย'));
      expect(m.severity, equals(Severity.moderate));
      // Position must point at the real ควย, not at the หี in หีบ.
      expect(text.substring(m.start, m.end), equals('ควย'));
    });
  });

  group('severityOf returns the HIGHEST severity present', () {
    final f = ThaiProfanityFilter();

    test('mild only', () {
      expect(f.severityOf('มึงเอย'), equals(Severity.mild));
    });

    test('mild + moderate -> moderate', () {
      expect(f.severityOf('มึงกับควย'), equals(Severity.moderate));
    });

    test('contains a severe word -> severe', () {
      expect(f.severityOf('มึงควยเย็ด'), equals(Severity.severe));
    });

    test('clean text -> null', () {
      expect(f.severityOf('สวัสดีครับ'), isNull);
      expect(f.severityOf('หีบใบใหญ่'), isNull);
    });
  });

  group('minSeverity filtering', () {
    final f = ThaiProfanityFilter(minSeverity: Severity.moderate);

    test('mild-only text is clean when minSeverity is moderate', () {
      expect(f.isClean('มึงกับกู'), isTrue);
      expect(f.hasProfanity('มึงกับกู'), isFalse);
      expect(f.findMatches('มึงกับกู'), isEmpty);
      expect(f.severityOf('มึงกับกู'), isNull);
    });

    test('moderate word still detected when minSeverity is moderate', () {
      expect(f.hasProfanity('ควย'), isTrue);
      expect(f.severityOf('ควย'), equals(Severity.moderate));
    });

    test('severe word detected when minSeverity is moderate', () {
      expect(f.hasProfanity('เย็ด'), isTrue);
      expect(f.severityOf('เย็ด'), equals(Severity.severe));
    });

    test('default filter (no minSeverity) DOES flag mild words', () {
      final def = ThaiProfanityFilter();
      expect(def.hasProfanity('มึงกับกู'), isTrue);
      expect(def.severityOf('มึงกับกู'), equals(Severity.mild));
    });
  });

  group('findMatches positions', () {
    final f = ThaiProfanityFilter();

    test('single match: word, severity, and span are correct', () {
      const text = 'ไอ้ควย';
      final matches = f.findMatches(text);
      expect(matches, hasLength(1));
      final m = matches.single;
      expect(m.word, equals('ควย'));
      expect(m.severity, equals(Severity.moderate));
      expect(text.substring(m.start, m.end), equals('ควย'));
    });

    test('each match span equals the offending substring in the ORIGINAL text',
        () {
      const text = 'มึงมันเหี้ยจริงๆ ไอ้ควย';
      final matches = f.findMatches(text);
      expect(matches, isNotEmpty);
      for (final m in matches) {
        // Indices must be valid against the original string.
        expect(m.start, inInclusiveRange(0, text.length));
        expect(m.end, inInclusiveRange(0, text.length));
        expect(m.start, lessThan(m.end));
        // The slice of the ORIGINAL text must contain the canonical word.
        // (Equality is the strong claim; for evasion-free input the slice IS the word.)
        expect(text.substring(m.start, m.end), equals(m.word),
            reason:
                'span must reproduce the matched word from the original text');
      }
    });

    test('matches are sorted by start and non-overlapping', () {
      const text = 'มึงมันเหี้ยจริงๆ ไอ้ควย';
      final matches = f.findMatches(text);
      expect(matches, isNotEmpty);
      for (var i = 1; i < matches.length; i++) {
        final prev = matches[i - 1];
        final cur = matches[i];
        expect(prev.start, lessThanOrEqualTo(cur.start),
            reason: 'matches must be sorted by start');
        expect(prev.end, lessThanOrEqualTo(cur.start),
            reason: 'matches must not overlap (prev.end <= cur.start)');
      }
    });

    test('multiple distinct bad words are all found', () {
      const text = 'มึงมันเหี้ยจริงๆ ไอ้ควย';
      final words = f.findMatches(text).map((m) => m.word).toSet();
      expect(words, containsAll(<String>['มึง', 'เหี้ย', 'ควย']));
    });
  });

  group('censor', () {
    final f = ThaiProfanityFilter();

    test('masks the bad-word span, preserves surrounding text', () {
      final out = f.censor('ไอ้ควย');
      // The censored output keeps the non-profane prefix and masks ควย.
      expect(out, startsWith('ไอ้'));
      expect(out, isNot(contains('ควย')));
      expect(out.endsWith('***'), isTrue,
          reason:
              'preserveLength default masks the 3-char ควย with 3 mask chars');
    });

    test('a clean string is returned unchanged', () {
      const clean = 'สวัสดีครับ ยินดีต้อนรับ';
      expect(f.censor(clean), equals(clean));
      expect(f.censor('หีบใบใหญ่'), equals('หีบใบใหญ่'));
    });

    test('preserveLength:true keeps the original string length', () {
      const text = 'ไอ้ควย';
      final out = f.censor(text, preserveLength: true);
      expect(out.length, equals(text.length));
    });

    test('preserveLength:false replaces the span with a non-empty fixed mask',
        () {
      const text = 'ไอ้ควย';
      final out = f.censor(text, preserveLength: false);
      // The exact fixed-mask length is implementation-defined, so assert only
      // robust properties: the profane span is gone, the prefix is preserved,
      // and a non-empty mask was substituted.
      expect(out, startsWith('ไอ้'));
      expect(out, isNot(contains('ควย')));
      expect(out.length, greaterThan('ไอ้'.length),
          reason: 'the substituted mask must be non-empty');
      // A fixed mask must not be longer than reproducing the original span.
      expect(out.length, lessThanOrEqualTo(text.length),
          reason: 'a fixed mask should be no longer than the original span');
    });

    test('custom maskChar is honoured', () {
      final out = f.censor('ไอ้ควย', maskChar: '#');
      expect(out, startsWith('ไอ้'));
      expect(out, isNot(contains('ควย')));
      expect(out, contains('#'));
      expect(out, isNot(contains('*')));
      expect(out, equals('ไอ้###'));
    });

    test('multiple bad words all masked, punctuation/spacing preserved', () {
      const text = 'มึง, ไอ้ควย!';
      final out = f.censor(text);
      // No profane substrings survive.
      expect(out, isNot(contains('มึง')));
      expect(out, isNot(contains('ควย')));
      // Surrounding punctuation/text preserved.
      expect(out, contains(','));
      expect(out, contains('!'));
      expect(out, contains('ไอ้'));
      // Default preserveLength keeps total length.
      expect(out.length, equals(text.length));
    });
  });
}
