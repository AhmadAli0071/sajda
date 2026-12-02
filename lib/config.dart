import 'l10n/translations.dart';

class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.sajda.online/api',
  );

  static const String appName = 'Sajda: Daily Athan & Qibla';
  static const String appTagline = 'Daily Athan & Qibla Companion';
}

class LanguageOption {
  final String code;
  final String name;
  final String nativeName;
  const LanguageOption(this.code, this.name, this.nativeName);
}

class AppStrings {
  static const Map<String, String> prayerNames = {
    'Fajr': 'فجر',
    'Sunrise': 'طلوع آفتاب',
    'Dhuhr': 'ظہر',
    'Asr': 'عصر',
    'Maghrib': 'مغرب',
    'Isha': 'عشاء',
  };

  /// Friday midday prayer label, gender-aware.
  ///
  /// Men attend the congregational Jumu'ah; women are not obligated to
  /// attend Jumu'ah and keep praying Zuhr. A user who has not disclosed a
  /// gender keeps the neutral "Friday" label this app used before gender
  /// preference existed. NEVER used for prayer-time maths — display only.
  static String fridayPrayerLabel({
    bool isUrdu = false,
    String gender = 'undisclosed',
  }) {
    switch (gender) {
      case 'female':
        return isUrdu ? 'ظہر' : 'Zuhr';
      case 'male':
        return isUrdu ? 'جمعہ' : 'Jummah';
      default:
        return isUrdu ? 'جمعہ' : 'Friday';
    }
  }

  /// Returns the localized display name for [prayerName]. On Fridays,
  /// Dhuhr resolves through [fridayPrayerLabel] (Zuhr / Jummah / Friday).
  static String prayerDisplayName(
    String prayerName, {
    bool isUrdu = false,
    DateTime? date,
    String gender = 'undisclosed',
  }) {
    final d = date ?? DateTime.now();
    if (prayerName == 'Dhuhr' && d.weekday == DateTime.friday) {
      return fridayPrayerLabel(isUrdu: isUrdu, gender: gender);
    }
    return isUrdu ? (prayerNames[prayerName] ?? prayerName) : prayerName;
  }

  static const List<LanguageOption> supportedLanguages = [
    LanguageOption('en', 'English', 'English'),
    LanguageOption('ur', 'Urdu', 'اردو'),
    LanguageOption('ar', 'Arabic', 'العربية'),
    LanguageOption('bn', 'Bengali', 'বাংলা'),
    LanguageOption('id', 'Indonesian', 'Bahasa Indonesia'),
    LanguageOption('tr', 'Turkish', 'Türkçe'),
    LanguageOption('fa', 'Persian', 'فارسی'),
    LanguageOption('hi', 'Hindi', 'हिन्दी'),
    LanguageOption('ms', 'Malay', 'Bahasa Melayu'),
    LanguageOption('fr', 'French', 'Français'),
  ];

  /// English-string -> { langCode: translation }. Full catalog lives in
  /// lib/l10n/translations.dart for the 8 non-English/Urdu languages.
  /// English and Urdu are provided inline at each AppState.t() call site.
  static const Map<String, Map<String, String>> translations = AppTranslations.data;
}
