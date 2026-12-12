import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/prayers/domain/entities/prayer_status_entity.dart';
import '../../features/prayers/ui/providers/prayer_provider.dart';
import '../../features/stats/ui/providers/stats_provider.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_fonts.dart';
import '../../shared/theme/prayer_colors.dart';
import '../../shared/theme/prayer_screen_theme.dart';
import '../../shared/theme/sky_theme.dart';
import 'calculation_methods.dart';
import 'location_sync.dart';

/// Where prayer times are calculated for: the place in use with today's
/// times there, how Deening finds it (the phone's location, or a city the
/// user picks), and how the times are calculated (method and Asr).
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});
  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  final _query = TextEditingController();
  final _queryFocus = FocusNode();
  final _scroll = ScrollController();
  Map<String, dynamic>? _saved;
  List<Map<String, dynamic>> _cities = [];
  bool _loading = true;
  bool _busy = false;
  bool _success = false;
  bool _searchOpen = false;
  String? _operation;
  String? _message;
  String? _searchMessage;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _query.dispose();
    _queryFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final saved = await ref.read(locationManagerProvider).load();
      if (mounted) {
        setState(() {
          _saved = saved;
          _message = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _success = false;
          _message = null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openSearch() {
    setState(() => _searchOpen = !_searchOpen);
    if (_searchOpen) _queryFocus.requestFocus();
  }

  Future<void> _search() async {
    if (_busy || _loading) return;
    if (_query.text.trim().length < 3) {
      setState(() => _searchMessage = 'Enter at least three letters.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _operation = 'search';
      _searchMessage = null;
      _cities = [];
    });
    try {
      final cities =
          await ref.read(locationManagerProvider).search(_query.text);
      if (mounted) {
        setState(() {
          _cities = cities;
          if (cities.isEmpty) {
            _searchMessage =
                'No matches. Try a nearby city, or add the country.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _searchMessage = 'City search is unavailable. Try again shortly.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _operation = null;
        });
      }
    }
  }

  Future<void> _chooseCity(Map<String, dynamic> city) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                city['name'] as String,
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _zoneLabel(city['timezone'] as String),
                style: const TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 14,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Prayer times will follow this city, even when you travel or "
                "GPS is off. Switch back to automatic at any time.",
                style: TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.inkSubtle,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: _buttonStyle,
                child: const Text('Use this city'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) await _save(city);
  }

  Future<void> _save([Map<String, dynamic>? city]) async {
    if (_busy || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _operation = city == null ? 'gps' : 'city';
      _message = null;
      _success = false;
    });
    try {
      final manager = ref.read(locationManagerProvider);
      Map<String, dynamic> saved;
      if (city == null) {
        if (!await manager.refresh(force: true)) {
          throw StateError('Location unavailable');
        }
        // The update has succeeded. A failed details fetch must not restore the
        // old manual city or report that saving failed.
        try {
          saved = await manager.load();
        } catch (_) {
          saved = {'manual': false, 'detailsPending': true};
        }
      } else {
        await manager.selectCity(city);
        // Reload for the new city's prayer times; the city is saved either way.
        try {
          saved = await manager.load();
        } catch (_) {
          saved = {...city, 'manual': true};
        }
      }
      if (!mounted) return;
      ref.invalidate(prayerStatusProvider);
      ref.invalidate(homeMonthDaysProvider);
      ref.invalidate(statsNotifierProvider);
      setState(() {
        _saved = saved;
        _cities = [];
        _query.clear();
        _searchMessage = null;
        _searchOpen = false;
        _success = true;
        _message = city == null
            ? 'Automatic location updated.'
            : 'Location changed to ${city['name']}.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = city == null
            ? "Couldn't find your location. Turn on GPS and internet, or "
                'choose a city. Your saved location is still in use.'
            : "Couldn't save this city. Your saved location is still in use. Try again.");
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _operation = null;
        });
        if (_scroll.hasClients) {
          await _scroll.animateTo(0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut);
        }
      }
    }
  }

  /// The user's own choices; null follows the region.
  String? get _chosenMethod =>
      _saved?['method_is_auto'] == true ? null : _saved?['method'] as String?;
  String? get _chosenMadhab =>
      _saved?['madhab_is_auto'] == true ? null : _saved?['madhab'] as String?;

  Future<void> _chooseMethod() async {
    final region = methodById(_saved?['region_method'] as String?);
    final choice = await _pickOption(
      title: 'Calculation method',
      intro: 'Methods differ mostly in when Fazr and Isha begin. '
          'Choose the one your mosque uses.',
      regionDetail: region == null
          ? 'Changes if you move.'
          : 'Uses ${region.name} here, and changes if you move.',
      options: [
        for (final method in calculationMethods)
          (method.id, method.name, method.detail),
      ],
      selected: _chosenMethod,
    );
    if (choice == null || choice.id == _chosenMethod) return;
    await _setCalculation(
      method: choice.id,
      madhab: _chosenMadhab,
      changed: 'method',
      message: choice.id == null
          ? 'Method now follows your region.'
          : 'Method changed to ${methodById(choice.id)!.name}.',
    );
  }

  Future<void> _chooseAsr() async {
    final region = asrById(_saved?['region_madhab'] as String?);
    final choice = await _pickOption(
      title: 'Asr time',
      intro: 'Schools differ only on when Asr begins. '
          'Choose the one your mosque follows.',
      regionDetail: region == null
          ? 'Changes if you move.'
          : 'Uses ${region.name} here, and changes if you move.',
      options: [
        for (final option in asrOptions)
          (option.id, option.name, option.detail),
      ],
      selected: _chosenMadhab,
    );
    if (choice == null || choice.id == _chosenMadhab) return;
    await _setCalculation(
      method: _chosenMethod,
      madhab: choice.id,
      changed: 'madhab',
      message: choice.id == null
          ? 'Asr now follows your region.'
          : 'Asr changed to ${asrById(choice.id)!.name}.',
    );
  }

  /// A sheet of choices with "For your region" first. Null when dismissed.
  Future<_Choice?> _pickOption({
    required String title,
    required String intro,
    required String regionDetail,
    required List<(String, String, String)> options,
    required String? selected,
  }) {
    return showModalBottomSheet<_Choice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(intro, style: _lineStyle),
            ),
            _OptionRow(
              name: 'For your region',
              detail: regionDetail,
              selected: selected == null,
              onTap: () => Navigator.pop(context, const _Choice(null)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Divider(height: 1, color: AppColors.cardBorder),
            ),
            for (final (id, name, detail) in options)
              _OptionRow(
                name: name,
                detail: detail,
                selected: selected == id,
                onTap: () => Navigator.pop(context, _Choice(id)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _setCalculation({
    required String? method,
    required String? madhab,
    required String changed,
    required String message,
  }) async {
    if (_busy || _loading) return;
    setState(() {
      _busy = true;
      _operation = changed;
      _message = null;
      _success = false;
    });
    try {
      final manager = ref.read(locationManagerProvider);
      await manager.setCalculation(method: method, madhab: madhab);
      // Reload for the new times; the choice is saved either way.
      Map<String, dynamic> saved;
      try {
        saved = await manager.load();
      } catch (_) {
        saved = {
          ..._saved!,
          'method': method ?? _saved!['region_method'],
          'madhab': madhab ?? _saved!['region_madhab'],
          'method_is_auto': method == null,
          'madhab_is_auto': madhab == null,
          // The old times no longer apply.
          'prayer_times': null,
        };
      }
      if (!mounted) return;
      ref.invalidate(prayerStatusProvider);
      setState(() {
        _saved = saved;
        _success = true;
        _message = message;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = changed == 'method'
            ? "Couldn't change the method. Your prayer times are unchanged. "
                'Try again.'
            : "Couldn't change the Asr time. Your prayer times are unchanged. "
                'Try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _operation = null;
        });
        if (_scroll.hasClients) {
          await _scroll.animateTo(0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut);
        }
      }
    }
  }

  ButtonStyle get _buttonStyle => FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(prayerStatusProvider).valueOrNull;
    final sky = SkyTheme.forPrayer(status?.currentPrayer);
    final wash = Color.lerp(
      Color.lerp(sky.top, sky.horizon, 0.5),
      Colors.white,
      0.82,
    )!;

    return Scaffold(
      backgroundColor: Colors.white,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // Off-white below, so the white panels stand out.
            colors: [wash, Color.lerp(wash, Colors.white, 0.6)!],
            stops: const [0, 0.5],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 8, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: AppColors.ink,
                      tooltip: 'Back',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  children: [
                    const Text(
                      'Location',
                      style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 34,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_message != null)
                      _Feedback(text: _message!, success: _success),
                    _current(),
                    const SizedBox(height: 32),
                    const Text(
                      'How Deening finds you',
                      style: TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _modes(),
                    if (_saved?['method'] != null) ...[
                      const SizedBox(height: 28),
                      const Text(
                        'How times are calculated',
                        style: TextStyle(
                          fontFamily: AppFonts.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _calculation(),
                    ],
                    const SizedBox(height: 24),
                    const Text(
                      'City search by Open-Meteo and GeoNames',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 11,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The place in use, how it is set, and today's prayer times there.
  Widget _current() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: LinearProgressIndicator(
          color: AppColors.ink,
          backgroundColor: AppColors.track,
          minHeight: 2,
        ),
      );
    }
    final saved = _saved;
    if (saved == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Your location couldn't be loaded", style: _titleStyle),
          const SizedBox(height: 4),
          const Text(
            'Check your connection, then try again.',
            style: _lineStyle,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _load,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.frame),
            ),
            child: const Text('Try again'),
          ),
        ],
      );
    }

    final manual = saved['manual'] == true;
    final known = saved['latitude'] != null || saved['detailsPending'] == true;
    final times = saved['prayer_times'] is Map
        ? Map<String, String>.from(saved['prayer_times'] as Map)
        : null;
    final timezone = saved['timezone'] as String?;

    if (!known) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No location yet', style: _titleStyle),
          SizedBox(height: 4),
          Text(
            'Prayer times need to know where you are. Choose how below.',
            style: _lineStyle,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          manual
              ? (saved['name'] as String? ?? 'Selected city')
              : "Your phone's location",
          style: _titleStyle,
        ),
        const SizedBox(height: 4),
        Text(
          manual
              ? 'Chosen by you. Stays until you change it.'
              : 'Automatic. Follows you as you travel.',
          style: _lineStyle,
        ),
        if (times != null && times.length == 5) ...[
          const SizedBox(height: 20),
          _TimesStrip(times: times),
          const SizedBox(height: 10),
          Text(
            timezone == null
                ? 'Today.'
                : 'Today in ${_zoneLabel(timezone)} time.',
            style: const TextStyle(
              fontFamily: AppFonts.text,
              fontSize: 12.5,
              color: AppColors.inkMuted,
            ),
          ),
        ],
      ],
    );
  }

  /// The two ways to set the location; the selected one is the one in use.
  Widget _modes() {
    final saved = _saved;
    final manual = saved?['manual'] == true;
    final known =
        saved?['latitude'] != null || saved?['detailsPending'] == true;
    final enabled = !_busy && !_loading;
    final automatic = known && !manual;
    final finding = _operation == 'gps';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ModeRow(
            title: 'Automatic',
            detail: finding
                ? 'Finding your location…'
                : "Uses your phone's location and updates as you travel.",
            selected: automatic,
            busy: finding,
            onTap: enabled && !automatic ? () => _save() : null,
            trailing: automatic && !finding
                ? TextButton(
                    onPressed: enabled ? () => _save() : null,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.ink,
                    ),
                    child: const Text('Refresh'),
                  )
                : null,
          ),
          Container(height: 1, color: AppColors.cardBorder),
          _ModeRow(
            title: 'A city I choose',
            detail: manual
                ? 'Search to change the city.'
                : 'For fixed times, or when GPS is off.',
            selected: manual,
            busy: false,
            onTap: enabled ? _openSearch : null,
            trailing: Icon(
              _searchOpen
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: AppColors.inkMuted,
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _searchOpen ? _searchPanel(enabled) : const SizedBox(),
          ),
        ],
      ),
    );
  }

  /// The method and Asr in use; each opens a sheet of choices.
  Widget _calculation() {
    final saved = _saved!;
    final enabled = !_busy && !_loading;
    final method = methodById(saved['method'] as String?);
    final asr = asrById(saved['madhab'] as String?);
    String note(bool auto) => auto ? 'Common in your region' : 'Chosen by you';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingRow(
            label: 'Method',
            value: method?.name ?? saved['method'] as String,
            note: note(saved['method_is_auto'] != false),
            busy: _operation == 'method',
            onTap: enabled ? _chooseMethod : null,
          ),
          Container(height: 1, color: AppColors.cardBorder),
          _SettingRow(
            label: 'Asr',
            value: asr?.name ?? saved['madhab'] as String,
            note: note(saved['madhab_is_auto'] != false),
            busy: _operation == 'madhab',
            onTap: enabled ? _chooseAsr : null,
          ),
        ],
      ),
    );
  }

  Widget _searchPanel(bool enabled) {
    final searching = _operation == 'search';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            focusNode: _queryFocus,
            enabled: enabled,
            maxLength: 100,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            onChanged: (_) => setState(() {
              _cities = [];
              _searchMessage = null;
            }),
            style: const TextStyle(
              fontFamily: AppFonts.text,
              fontSize: 15,
              color: AppColors.ink,
            ),
            decoration: InputDecoration(
              hintText: 'City, e.g. Dhaka',
              counterText: '',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: searching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.ink,
                        ),
                      ),
                    )
                  : IconButton(
                      onPressed: enabled ? _search : null,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      color: AppColors.ink,
                      tooltip: 'Search cities',
                    ),
              filled: true,
              fillColor: AppColors.canvas,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.ink, width: 1.2),
              ),
            ),
          ),
          if (_searchMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12, left: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(_searchMessage!, style: _lineStyle),
              ),
            ),
          if (_cities.isNotEmpty) const SizedBox(height: 6),
          for (final city in _cities)
            _CityRow(
              name: city['name'] as String,
              zone: _zoneLabel(city['timezone'] as String),
              onTap: enabled ? () => _chooseCity(city) : null,
            ),
          if (_operation == 'city')
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Saving city…', style: _lineStyle),
            ),
        ],
      ),
    );
  }
}

const _titleStyle = TextStyle(
  fontFamily: AppFonts.text,
  fontSize: 22,
  fontWeight: FontWeight.w600,
  color: AppColors.ink,
  height: 1.25,
);

const _lineStyle = TextStyle(
  fontFamily: AppFonts.text,
  fontSize: 14,
  color: AppColors.inkSubtle,
  height: 1.35,
);

/// "Asia/Dhaka" reads as "Asia/Dhaka"; "America/New_York" as
/// "America/New York".
String _zoneLabel(String zone) => zone.replaceAll('_', ' ');

/// Today's five start times at the location, each beside its prayer's color.
class _TimesStrip extends StatelessWidget {
  final Map<String, String> times;

  const _TimesStrip({required this.times});

  @override
  Widget build(BuildContext context) {
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          for (final prayer in prayerOrder)
            Expanded(
              child: _TimeColumn(
                prayer: prayer,
                time: times[prayer] ?? '',
                use24h: use24h,
              ),
            ),
        ],
      ),
    );
  }
}

class _TimeColumn extends StatelessWidget {
  final String prayer;
  final String time;
  final bool use24h;

  const _TimeColumn({
    required this.prayer,
    required this.time,
    required this.use24h,
  });

  @override
  Widget build(BuildContext context) {
    final label = PrayerScreenTheme.byPrayer[prayer]!.label;
    final (clock, suffix) = _format(time, use24h);
    return Semantics(
      label: '$label $clock${suffix.isEmpty ? '' : ' $suffix'}',
      excludeSemantics: true,
      child: Column(
        children: [
          // A fixed height keeps every time on one line, shrunk name or not.
          SizedBox(
            height: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: PrayerColors.of(prayer),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 5),
                // Narrow phones shrink a long name rather than cut it.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              clock,
              style: const TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (suffix.isNotEmpty)
            Text(
              suffix,
              style: const TextStyle(
                fontFamily: AppFonts.text,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: AppColors.inkMuted,
              ),
            ),
        ],
      ),
    );
  }

  /// "17:05" as ("5:05", "PM"), or unchanged in 24-hour mode.
  static (String, String) _format(String hhmm, bool use24h) {
    final parts = hhmm.split(':');
    final hour = int.tryParse(parts.first);
    if (use24h || hour == null || parts.length != 2) return (hhmm, '');
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    return ('$h12:${parts[1]}', hour < 12 ? 'AM' : 'PM');
  }
}

class _ModeRow extends StatelessWidget {
  final String title;
  final String detail;
  final bool selected;
  final bool busy;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _ModeRow({
    required this.title,
    required this.detail,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: busy
                    ? const Padding(
                        padding: EdgeInsets.all(2),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.ink,
                        ),
                      )
                    : _RadioMark(selected: selected),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 4),
                trailing!,
              ] else
                const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet's answer. [id] is null for "For your region".
class _Choice {
  final String? id;

  const _Choice(this.id);
}

/// A setting in use: what it is, its value, and where the value comes from.
class _SettingRow extends StatelessWidget {
  final String label;
  final String value;
  final String note;
  final bool busy;
  final VoidCallback? onTap;

  const _SettingRow({
    required this.label,
    required this.value,
    required this.note,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      busy ? 'Saving…' : note,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                height: 24,
                child: busy
                    ? const Padding(
                        padding: EdgeInsets.all(3),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.ink,
                        ),
                      )
                    : const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.inkMuted,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One choice in a sheet, checked when it is the one in use.
class _OptionRow extends StatelessWidget {
  final String name;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  const _OptionRow({
    required this.name,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontFamily: AppFonts.text,
                        fontSize: 13,
                        color: AppColors.inkSubtle,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 24,
                child: selected
                    ? const Icon(Icons.check_rounded, color: AppColors.ink)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A radio-style mark: a filled center when selected.
class _RadioMark extends StatelessWidget {
  final bool selected;

  const _RadioMark({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? AppColors.ink : AppColors.grey300,
          width: selected ? 6 : 1.5,
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  final String name;
  final String zone;
  final VoidCallback? onTap;

  const _CityRow({required this.name, required this.zone, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.place_outlined, color: AppColors.inkMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontFamily: AppFonts.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    zone,
                    style: const TextStyle(
                      fontFamily: AppFonts.text,
                      fontSize: 12.5,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// The result of the last change: a quiet confirmation, or what went wrong
/// and what still holds.
class _Feedback extends StatelessWidget {
  final String text;
  final bool success;

  const _Feedback({required this.text, required this.success});

  @override
  Widget build(BuildContext context) {
    const good = Color(0xFF176648);
    const bad = Color(0xFFA33327);
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: success ? const Color(0xFFE8F5EF) : const Color(0xFFFFF0ED),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              success
                  ? Icons.check_circle_rounded
                  : Icons.error_outline_rounded,
              color: success ? good : bad,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: AppFonts.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                  color: success ? good : bad,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
