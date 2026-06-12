import 'severity.dart';

/// Default Thai profanity word list, keyed by the (already normalized) bad word
/// mapped to its [Severity].
///
/// Each key is stored in the **bare normalized form** the [Normalizer] produces:
/// no spaces, no zero-width characters, and no repeated-character runs (so the
/// stretched `เหี้ยยยย` is matched by the single entry `เหี้ย`). Keep new
/// entries in that same shape or they will never match.
///
/// Severity guidance used when curating this list:
///
/// * [Severity.mild] — informal/rude pronouns and insults that many products
///   tolerate in casual chat (e.g. กู, มึง).
/// * [Severity.moderate] — clearly vulgar words most products censor.
/// * [Severity.severe] — strongly offensive, sexual, or hateful language.
///
/// This map is intentionally a **starter** set. Users are expected to extend or
/// override it through the filter's configuration rather than editing the
/// package, so treat these values as sensible defaults, not an exhaustive list.
const Map<String, Severity> defaultBadWords = <String, Severity>{
  // --- mild: rude/informal pronouns and light insults ---
  'กู': Severity.mild,
  'มึง': Severity.mild,
  'แม่ง': Severity.mild, // contracted "แม่มึง", used as an intensifier
  'โง่': Severity.mild,
  'งี่เง่า': Severity.mild,
  'ตอแหล': Severity.mild, // liar / two-faced
  // NOTE: บ้า / เวร / ควาย / สัตว์ / ขี้ were intentionally left OUT of the
  // defaults: their dominant everyday meaning (บ้าน "house", เวรกรรม "karma" /
  // เข้าเวร "work shift", ควาย/สัตว์ as literal animals, the productive prefix
  // ขี้- "prone to") makes substring matching far too false-positive-heavy.
  // Add them via the filter's extraWords if you want them.

  // --- moderate: clearly vulgar ---
  'ควย': Severity.moderate,
  'หี': Severity.moderate,
  'สัส': Severity.moderate,
  'ระยำ': Severity.moderate,
  'สัด': Severity.moderate, // softened spelling of สัตว์ used as an insult
  'ชาติหมา': Severity.moderate,
  'จัญไร': Severity.moderate,
  'แตด': Severity.moderate, // clitoris, vulgar
  'ดอกทอง': Severity.moderate, // promiscuous woman (insult)
  'กะหรี่': Severity.moderate, // prostitute (slur)
  'อีดอก': Severity.moderate,
  'ตูด': Severity.moderate, // backside, vulgar
  'เยี่ยว': Severity.moderate, // urine, crude
  'ส้นตีน': Severity.moderate, // "heel of the foot", contemptuous

  // --- severe: sexual / strongly offensive ---
  'เย็ด': Severity.severe,
  'เหี้ย': Severity.severe, // strong all-purpose curse
  'หำ': Severity.severe, // male genitals, vulgar
  'หัวควย': Severity.severe,
  'รูตูด': Severity.severe,
  'หื่น': Severity.severe, // lecherous
  'เงี่ยน': Severity.severe, // horny, explicit
  'แม่มึง': Severity.severe, // "your mother", strong
  'พ่อมึง': Severity.severe, // "your father", strong
  'อมนกเขา': Severity.severe, // explicit sexual phrase
  'เอากัน': Severity.severe, // to have sex, vulgar
  'เด้า': Severity.severe, // to thrust, explicit
};

/// Clean Thai words that *contain* a profane entry as a substring and therefore
/// must **not** be flagged.
///
/// The filter suppresses any bad-word hit that falls fully inside one of these
/// allow-list words. For example `หีบ` ("chest/box") contains `หี`, and `สัสดี`
/// (a military clerk rank) contains `สัส`, but neither is profane.
///
/// Like [defaultBadWords], these are stored in the bare normalized form and are
/// meant to be extended by users through the filter's configuration.
const Set<String> defaultAllowList = <String>{
  // contains หี
  'หีบ', // chest / box / coffin
  'หีบเพลง', // accordion / music box
  'สัตหีบ', // Sattahip (district in Chonburi)
  'หีนยาน', // Hinayana (Buddhist tradition)
  'มหีศวร', // a name/epithet (Maha-ishvara)

  // contains สัส
  'สัสดี', // military enlistment clerk (rank)

  // contains สัด / สัตว์
  'สัดส่วน', // proportion
  'สัตว์เลี้ยง', // pet
  'สัตวแพทย์', // veterinarian

  // contains มัน (not in bad list by default, but defensive for user additions)
  'มันฝรั่ง', // potato
  'มันสำปะหลัง', // cassava
  'มันส์', // "fun / awesome" slang

  // contains กู
  'กูเกิล', // Google (transliteration)
  'กูเกิ้ล', // Google (alt spelling)
  'ตระกูล', // family / lineage
  'กูรู', // guru / expert
  'อากู๋', // affectionate "uncle" (Chinese-Thai)
  'กูปอง', // coupon

  // contains มึง
  'ขมึงทึง', // stern / scowling
  'ขมึง', // to glare
  'ตะมึง', // to stare fixedly

  // contains เหี้ย
  'เหี้ยน', // completely / all gone

  // contains กะหรี่ (the curry dish, not the slur)
  'แกงกะหรี่', // curry
  'ผงกะหรี่', // curry powder
  'ข้าวกะหรี่', // curry rice

  // contains ดอกทอง (the flame-tree flower, not the insult)
  'ดอกทองกวาว', // flame-of-the-forest flower

  // contains แตก
  'แตกต่าง', // different
  'แตกหัก', // to break decisively
};
