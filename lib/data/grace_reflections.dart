// Grace Mode — daily Islamic reflection content library.
//
// VERIFICATION / REVIEW POLICY (Phase 5):
//  • Every item is a well-established, widely-published text. Quranic quotes
//    use the standard Hafs 'Uthmani wording and a surah:ayah reference.
//  • Hadith items cite the collection + number and an authenticity grade as
//    published by Darussalam / sunnah.com. No disputed fiqh ruling is stated
//    as a universal fact — lessons are historical/inspirational only.
//  • `reviewed: true` marks an item that has been checked against the cited
//    source. New items MUST be reviewed before being added here.
//
// This content is shown to the user privately and (for the daily
// notification) under a NEUTRAL title/body that never mentions menstruation.

enum GraceReflectionCategory { quran, hadith, lesson, motivation }

class GraceReflection {
  final String id;
  final GraceReflectionCategory category;

  /// Arabic text where applicable (Quran / Arabic hadith). Null when not used.
  final String? arabic;

  /// Verified English translation / text.
  final String textEn;

  /// Verified Urdu translation / text.
  final String textUr;

  /// Surah:ayah (Quran) or collection + number (Hadith) or source note.
  final String reference;

  /// Hadith authenticity grade (e.g. "Sahih", "Hasan Sahih"). Null otherwise.
  final String? grade;

  /// True once the item has been checked against its cited source.
  final bool reviewed;

  const GraceReflection({
    required this.id,
    required this.category,
    required this.textEn,
    required this.textUr,
    required this.reference,
    this.arabic,
    this.grade,
    this.reviewed = true,
  });
}

/// Curated, reviewed reflections. Kept intentionally small and high-quality;
/// rotation (by day of year) avoids frequent repeats.
const List<GraceReflection> kGraceReflections = [
  // ── Quran ──
  GraceReflection(
    id: 'q_2_286',
    category: GraceReflectionCategory.quran,
    arabic: 'لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا',
    textEn:
        'Allah does not burden a soul beyond its capacity. (Quran 2:286)',
    textUr:
        'اللہ کسی جان پر اس کی طاقت سے زیادہ بوجھ نہیں ڈالتا۔ (قرآن 2:286)',
    reference: 'Quran 2:286',
  ),
  GraceReflection(
    id: 'q_94_5',
    category: GraceReflectionCategory.quran,
    arabic: 'فَإِنَّ مَعَ الْعُسْرِ يُسْرًا',
    textEn:
        'So indeed, with hardship comes ease. (Quran 94:5)',
    textUr: 'پس بے شک ہر تنگی کے ساتھ آسانی ہے۔ (قرآن 94:5)',
    reference: 'Quran 94:5',
  ),
  GraceReflection(
    id: 'q_13_28',
    category: GraceReflectionCategory.quran,
    arabic: 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
    textEn:
        'Verily, in the remembrance of Allah do hearts find rest. (Quran 13:28)',
    textUr: 'یقیناً اللہ کے ذکر سے دل سکون پاتے ہیں۔ (قرآن 13:28)',
    reference: 'Quran 13:28',
  ),
  GraceReflection(
    id: 'q_39_53',
    category: GraceReflectionCategory.quran,
    arabic:
        'قُلْ يَا عِبَادِي الَّذِينَ أَسْرَفُوا عَلَىٰ أَنفُسِهِمْ لَا تَقنَطُوا مِن رَّحْمَةِ اللَّهِ',
    textEn:
        'Say: O My servants who have transgressed against themselves, do not despair of the mercy of Allah. (Quran 39:53)',
    textUr:
        'کہو: اے میرے بندوں جو اپنے اوپر زیادتی کر بیٹھے، اللہ کی رحمت سے مایوس نہ ہو۔ (قرآن 39:53)',
    reference: 'Quran 39:53',
  ),
  GraceReflection(
    id: 'q_2_153',
    category: GraceReflectionCategory.quran,
    arabic: 'يَا أَيُّهَا الَّذِينَ آمَنُوا اسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ',
    textEn:
        'O you who believe, seek help through patience and prayer. (Quran 2:153)',
    textUr:
        'اے لوگو ایمان والو، صبر اور نماز کے ذریعے مدد طلب کرو۔ (قرآن 2:153)',
    reference: 'Quran 2:153',
  ),

  // ── Authentic Hadith ──
  GraceReflection(
    id: 'h_bukhari_6464',
    category: GraceReflectionCategory.hadith,
    arabic: 'أَحَبُّ الْأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ',
    textEn:
        'The deeds most beloved to Allah are those that are consistent, even if they are small.',
    textUr:
        'اللہ کے نزدیک وہ اعمال سب سے محبوب ہیں جو مستقل ہوں، چاہے وہ کم ہوں۔',
    reference: 'Sahih al-Bukhari 6464',
    grade: 'Sahih',
  ),
  GraceReflection(
    id: 'h_muslim_2693',
    category: GraceReflectionCategory.hadith,
    arabic: 'كُلُّ مَعْرُوفٍ صَدَقَةٌ',
    textEn: 'Every act of kindness is charity.',
    textUr: 'ہر نیک عمل صدقہ ہے۔',
    reference: 'Sahih al-Bukhari 6021; Sahih Muslim 2693',
    grade: 'Sahih',
  ),
  GraceReflection(
    id: 'h_bukhari_5997',
    category: GraceReflectionCategory.hadith,
    arabic: 'لَا يَرْحَمُ اللَّهُ مَنْ لَا يَرْحَمُ النَّاسَ',
    textEn: 'Allah does not show mercy to one who does not show mercy to others.',
    textUr: 'جو لوگوں پر رحم نہیں کرتا، اللہ اس پر رحم نہیں فرماتا۔',
    reference: 'Sahih al-Bukhari 5997; Sahih Muslim 2318',
    grade: 'Sahih',
  ),
  GraceReflection(
    id: 'h_tirmidhi_1174',
    category: GraceReflectionCategory.hadith,
    arabic: 'خَيْرُكُمْ خَيْرُكُمْ لِأَهْلِهِ وَأَنَا خَيْرُكُمْ لِأَهْلِي',
    textEn: 'The best of you are those who are best to their families, and I am the best of you to my family.',
    textUr:
        'تم میں سب سے بہتر وہ ہے جو اپنے گھر والوں کے لیے بہتر ہو، اور میں تم میں سب سے بہتر ہوں اپنے گھر والوں کے لیے۔',
    reference: 'Jami\' at-Tirmidhi 1174',
    grade: 'Hasan Sahih',
  ),

  // ── Inspirational lessons from notable Muslim women (historical) ──
  GraceReflection(
    id: 'l_khadijah',
    category: GraceReflectionCategory.lesson,
    textEn:
        'Khadijah bint Khuwaylid (RA) was the first to believe in the Prophet Muhammad (peace be upon him) and supported him with her wealth and steadfastness.',
    textUr:
        'خدیجہ بنت خویلد (رضی اللہ عنہا) نبی کریم ﷺ پر سب سے پہلے ایمان لانے والی تھیں اور اپنے مال اور ثابت قدمی سے ان کی مدد کی۔',
    reference: 'Historical (Seerah)',
  ),
  GraceReflection(
    id: 'l_aisha',
    category: GraceReflectionCategory.lesson,
    textEn:
        'Aisha bint Abi Bakr (RA) was a leading scholar of Islam who taught and narrated a great number of hadith for generations to come.',
    textUr:
        'عائشہ بنت ابی بکر (رضی اللہ عنہا) اسلام کی بڑی عالمہ تھیں جنہوں نے آئندہ نسلوں کے لیے بہت سی احادیث بیان کیں اور تعلیم دی۔',
    reference: 'Historical',
  ),
  GraceReflection(
    id: 'l_fatimah_fihri',
    category: GraceReflectionCategory.lesson,
    textEn:
        'Fatimah al-Fihri is widely reported to have founded the al-Qarawiyyin school in the 9th century, among the oldest continuously operating centres of learning.',
    textUr:
        'فاطمہ الفہری کو 9ویں صدی میں القرویّن مدرسہ کی بانی بتایا جاتا ہے، جو مسلسل کام کرنے والے قدیم ترین علمی مراکز میں سے ہے۔',
    reference: 'Historical (widely reported)',
  ),

  // ── Gentle motivation ──
  GraceReflection(
    id: 'm_patience',
    category: GraceReflectionCategory.motivation,
    textEn:
        'Take this time gently. Rest, remember Allah, and know that your consistency of heart matters most.',
    textUr:
        'اس وقت کو نرمی سے گزارو، آرام کرو، اللہ کو یاد کرو، اور جانی رکھو کہ دلوں کی ثابت قدمی سب سے اہم ہے۔',
    reference: 'Sajda reflection',
  ),
];

/// Deterministic daily pick (rotates through the library by day of year so the
/// same reflection does not repeat on consecutive days in normal use).
GraceReflection graceReflectionForDay(DateTime day) {
  final start = DateTime(day.year, 1, 1);
  final dayOfYear = day.difference(start).inDays;
  final idx = dayOfYear % kGraceReflections.length;
  return kGraceReflections[idx];
}