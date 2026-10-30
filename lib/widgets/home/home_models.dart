class HomePrayerViewData {
  final String heroLabel;
  final String prayerName;
  final String prayerTime;
  final bool waiting;
  final double progress;
  final String countdown;
  final String? nextLine;
  final bool loading;

  const HomePrayerViewData({
    required this.heroLabel,
    required this.prayerName,
    required this.prayerTime,
    required this.waiting,
    required this.progress,
    required this.countdown,
    this.nextLine,
    this.loading = false,
  });
}
