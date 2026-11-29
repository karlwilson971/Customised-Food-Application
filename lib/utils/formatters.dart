/// Lightweight date, time, and numeric formatting utilities with zero external packages.
class AppFormatters {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static String shortDate(DateTime date) {
    final weekday = _weekdays[date.weekday - 1];
    final month = _months[date.month - 1];
    return '$weekday, $month ${date.day}';
  }

  static String relativeTime(DateTime timestamp, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(timestamp);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays}d ago';
  }

  static String currency(double amount) => 'AED ${amount.toStringAsFixed(2)}';

  static String grams(double value) {
    if (value == value.roundToDouble()) {
      return '${value.round()}g';
    }
    return '${value.toStringAsFixed(1)}g';
  }

  static String batchWeight(double singleMealGrams, int mealCount) {
    final totalGrams = singleMealGrams * mealCount;
    if (totalGrams >= 1000) {
      return '${(totalGrams / 1000).toStringAsFixed(2)} kg';
    }
    return '${totalGrams.round()}g';
  }
}
