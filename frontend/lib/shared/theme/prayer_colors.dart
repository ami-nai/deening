import 'package:flutter/material.dart';

/// Each prayer's mark color in charts, from dawn teal to night indigo: the
/// prayer screens' skies, deepened to stay legible as small marks on white.
///
/// Checked with the dataviz palette validator (light, on white): lightness
/// band, chroma floor, colour-blind and normal-vision separation between
/// neighbouring rows all pass. Zuhr's gold sits under 3:1 on white, so every
/// chart that uses these colors also names each prayer in text.
class PrayerColors {
  static const fazr = Color(0xFF00869E);
  static const zuhr = Color(0xFFE0A812);
  static const asr = Color(0xFFD2501A);
  static const maghrib = Color(0xFFA23379);
  static const isha = Color(0xFF5045B4);

  static const _byPrayer = {
    'fazr': fazr,
    'zuhr': zuhr,
    'asr': asr,
    'maghrib': maghrib,
    'isha': isha,
  };

  static Color of(String prayer) =>
      _byPrayer[prayer] ?? const Color(0xFF687286);

  // One hue per prayer, four steps of it:
  /// Prayed on time.
  static Color onTime(String prayer) => of(prayer);

  /// Prayed later, as kaza: a faded mark, as GitHub fades a quiet day.
  static Color kaza(String prayer) => of(prayer).withValues(alpha: 0.38);

  /// Not marked: the track the marks sit on.
  static Color missed(String prayer) => of(prayer).withValues(alpha: 0.12);

  /// Its time hasn't come yet.
  static Color notYet(String prayer) => of(prayer).withValues(alpha: 0.045);
}
