/// A way of calculating prayer times, by the id the backend uses.
class CalculationMethodInfo {
  final String id;

  /// Full name, for the list of methods.
  final String name;

  /// Short name, where space is tight.
  final String shortName;

  /// What sets it apart, and where it is commonly used.
  final String detail;

  const CalculationMethodInfo(this.id, this.name, this.shortName, this.detail);
}

/// The methods the backend supports (`prayer_times.METHODS`).
const calculationMethods = [
  CalculationMethodInfo(
    'muslim_world_league',
    'Muslim World League',
    'Muslim World League',
    'Fazr 18°, Isha 17°. Europe, the Far East and parts of the Americas.',
  ),
  CalculationMethodInfo(
    'karachi',
    'University of Islamic Sciences, Karachi',
    'Karachi',
    'Fazr 18°, Isha 18°. Bangladesh, Pakistan, India and Afghanistan.',
  ),
  CalculationMethodInfo(
    'egyptian',
    'Egyptian General Authority of Survey',
    'Egyptian',
    'Fazr 19.5°, Isha 17.5°. Africa, Syria, Iraq and Lebanon.',
  ),
  CalculationMethodInfo(
    'umm_al_qura',
    'Umm al-Qura, Makkah',
    'Umm al-Qura',
    'Fazr 18.5°, Isha 90 minutes after Maghrib. Saudi Arabia.',
  ),
  CalculationMethodInfo(
    'dubai',
    'Dubai',
    'Dubai',
    'Fazr 18.2°, Isha 18.2°. The United Arab Emirates.',
  ),
  CalculationMethodInfo(
    'qatar',
    'Qatar',
    'Qatar',
    'Fazr 18°, Isha 90 minutes after Maghrib. Qatar.',
  ),
  CalculationMethodInfo(
    'kuwait',
    'Kuwait',
    'Kuwait',
    'Fazr 18°, Isha 17.5°. Kuwait.',
  ),
  CalculationMethodInfo(
    'north_america',
    'Islamic Society of North America',
    'ISNA',
    'Fazr 15°, Isha 15°. The United States and Canada.',
  ),
  CalculationMethodInfo(
    'singapore',
    'Singapore',
    'Singapore',
    'Fazr 20°, Isha 18°. Singapore, Malaysia and Indonesia.',
  ),
  CalculationMethodInfo(
    'uoif',
    'Union of Islamic Organisations of France',
    'UOIF',
    'Fazr 12°, Isha 12°. France.',
  ),
];

CalculationMethodInfo? methodById(String? id) {
  for (final method in calculationMethods) {
    if (method.id == id) return method;
  }
  return null;
}

/// How Asr is timed (`prayer_times.MADHABS`).
class AsrOption {
  final String id;
  final String name;
  final String detail;

  const AsrOption(this.id, this.name, this.detail);
}

const asrOptions = [
  AsrOption(
    'shafi',
    "Standard (Shafi'i, Maliki, Hanbali)",
    "When an object's shadow equals its length.",
  ),
  AsrOption(
    'hanafi',
    'Hanafi',
    "When an object's shadow is twice its length. Later than standard.",
  ),
];

AsrOption? asrById(String? id) {
  for (final option in asrOptions) {
    if (option.id == id) return option;
  }
  return null;
}
