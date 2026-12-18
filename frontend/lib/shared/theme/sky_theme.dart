import 'package:flutter/material.dart';

/// The sky behind home at a given prayer, in the colours of that prayer's
/// own screen ([PrayerScreenTheme]) so home and the prayer feel like one
/// place. Light skies carry dark ink; the ground below the horizon has its
/// own ink, since it is often darker than the sky.
class SkyPalette {
  final Color top;
  final Color horizon;
  final Color ground;
  final Color deep;

  /// Light caught on the land just below the horizon, easing the sky's
  /// colour into the ground's. Without it the ground starts at the horizon.
  final Color? landLight;

  /// Text and lines above the horizon (header, prayer name, upper path).
  final Color skyInk;

  /// Text and lines below the horizon (Fajr/Isha, the month).
  final Color groundInk;

  /// The sun or moon on the day's path, and the light around it.
  final Color body;
  final Color glow;
  final bool isMoon;

  /// How many stars to scatter in the upper sky, and how bright they are.
  final int stars;
  final double starOpacity;

  const SkyPalette({
    required this.top,
    required this.horizon,
    required this.ground,
    required this.deep,
    required this.skyInk,
    required this.groundInk,
    required this.body,
    required this.glow,
    this.landLight,
    this.isMoon = false,
    this.stars = 0,
    this.starOpacity = 0,
  });

  /// Whether the sky is light, so system bars over it need dark icons.
  bool get isLightSky => skyInk.computeLuminance() < 0.5;

  /// The colour the ground starts at, right under the horizon.
  Color get groundStart => landLight ?? ground;

  static SkyPalette lerp(SkyPalette a, SkyPalette b, double t) {
    Color mix(Color x, Color y) => Color.lerp(x, y, t)!;
    return SkyPalette(
      top: mix(a.top, b.top),
      horizon: mix(a.horizon, b.horizon),
      ground: mix(a.ground, b.ground),
      deep: mix(a.deep, b.deep),
      landLight: mix(a.groundStart, b.groundStart),
      skyInk: mix(a.skyInk, b.skyInk),
      groundInk: mix(a.groundInk, b.groundInk),
      body: mix(a.body, b.body),
      glow: mix(a.glow, b.glow),
      isMoon: t < 0.5 ? a.isMoon : b.isMoon,
      stars: t < 0.5 ? a.stars : b.stars,
      starOpacity: a.starOpacity + (b.starOpacity - a.starOpacity) * t,
    );
  }
}

class SkyTheme {
  /// Fajr screen: soft white into peach, deep teal below.
  static const fazr = SkyPalette(
    top: Color(0xFFFBF4EA),
    horizon: Color(0xFFF6DAAE),
    ground: Color(0xFF1E6A7A),
    deep: Color(0xFF103B45),
    skyInk: Color(0xFF1B2D38),
    groundInk: Colors.white,
    body: Color(0xFFFDE3B7),
    glow: Color(0xFFFFF1DA),
  );

  /// Between sunrise and Zuhr, when no prayer is due: clear early light
  /// over a fresh green-teal land, the risen sun a warm gold.
  static const morning = SkyPalette(
    top: Color(0xFFF6F9F4),
    horizon: Color(0xFFF2E2AE),
    ground: Color(0xFF2D7364),
    deep: Color(0xFF133D35),
    skyInk: Color(0xFF1A2A25),
    groundInk: Colors.white,
    body: Color(0xFFFFCF4D),
    glow: Color(0xFFFFEDA8),
  );

  /// Zuhr screen: white into bright yellow, warm gold below.
  static const zuhr = SkyPalette(
    top: Color(0xFFFFFAE6),
    horizon: Color(0xFFEDCC29),
    ground: Color(0xFFF4CE67),
    deep: Color(0xFFE2B347),
    skyInk: Color(0xFF2A2207),
    groundInk: Color(0xFF2A2207),
    body: Color(0xFFEEFF00),
    glow: Color(0xFFFFE45C),
  );

  /// Asr screen: amber into orange, warm olive land below (a deeper shade of
  /// the prayer screen's olive, so white text on it stays readable). The
  /// late light turns the land gold at the horizon, bridging orange and olive.
  static const asr = SkyPalette(
    top: Color(0xFFEDA229),
    horizon: Color(0xFFFF9D3C),
    landLight: Color(0xFFA88B3A),
    ground: Color(0xFF5E6B2E),
    deep: Color(0xFF262B12),
    skyInk: Color(0xFF2E1B04),
    groundInk: Colors.white,
    body: Color(0xFFFF7B25),
    glow: Color(0xFFFFD08A),
  );

  /// Maghrib screen: rose into ember orange, deep violet below.
  static const maghrib = SkyPalette(
    top: Color(0xFFF3B3C5),
    horizon: Color(0xFFFF7B25),
    ground: Color(0xFF3A1446),
    deep: Color(0xFF15082B),
    skyInk: Color(0xFF2E1020),
    groundInk: Colors.white,
    body: Color(0xFFFF6500),
    glow: Color(0xFFFFB27A),
  );

  /// Isha screen: deep violet into black, with stars.
  static const isha = SkyPalette(
    top: Color(0xFF200F40),
    horizon: Color(0xFF2E1D5A),
    ground: Color(0xFF0F0520),
    deep: Color(0xFF000000),
    skyInk: Colors.white,
    groundInk: Colors.white,
    body: Color(0xFFF2F0E6),
    glow: Color(0xFFD9D4F2),
    isMoon: true,
    stars: 60,
    starOpacity: 0.9,
  );

  /// While today's status is loading, or when no location is set.
  static const neutral = SkyPalette(
    top: Color(0xFF151C45),
    horizon: Color(0xFF6E7FB2),
    ground: Color(0xFF1C2147),
    deep: Color(0xFF0D1029),
    skyInk: Colors.white,
    groundInk: Colors.white,
    body: Color(0xFFF4F1E8),
    glow: Color(0xFFF4F1E8),
    stars: 12,
    starOpacity: 0.35,
  );

  static const _byPrayer = {
    'fazr': fazr,
    'morning': morning,
    'zuhr': zuhr,
    'asr': asr,
    'maghrib': maghrib,
    'isha': isha,
  };

  /// The sky for a phase of the day: a prayer, or `'morning'` between
  /// sunrise and Zuhr (`PrayerStatusEntity.phase`).
  static SkyPalette forPrayer(String? prayer) => _byPrayer[prayer] ?? neutral;
}
