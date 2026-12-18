import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/ui/providers/auth_provider.dart';
import '../../features/prayers/ui/providers/prayer_provider.dart';
import '../../features/stats/ui/providers/stats_provider.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_fonts.dart';
import '../../shared/theme/sky_theme.dart';
import '../error/exceptions.dart';
import 'calculation_methods.dart';
import 'choice_row.dart';
import 'city_search.dart';
import 'location_sync.dart';

/// First-run setup, required before the app can be used: where the user is,
/// how prayer times are calculated, and which Asr they follow. Each can be
/// changed later on the Location page.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  static const _stepCount = 3;

  int _step = 0;

  /// The saved location, as the backend reports it; null until there is one.
  Map<String, dynamic>? _place;
  bool _loading = true;
  bool _searchOpen = false;

  /// What is in progress: 'gps', 'city', 'finish' or 'logout'.
  String? _busy;
  String? _error;

  /// The method chosen; null follows the region.
  String? _method;

  /// The Asr chosen. There is no default: it is the user's own.
  String? _madhab;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    try {
      final saved = await ref.read(locationManagerProvider).load();
      if (!mounted) return;
      if (saved['setup_complete'] == true) {
        // Finished already (e.g. on another device): nothing to ask.
        await _goHome();
        return;
      }
      setState(() {
        if (saved['latitude'] != null) _place = saved;
        // Keep choices made before, e.g. when setup was left halfway.
        if (saved['method_is_auto'] == false) {
          _method = saved['method'] as String?;
        }
        if (saved['madhab_is_auto'] == false) {
          _madhab = saved['madhab'] as String?;
        }
      });
    } catch (_) {
      // Nothing to show yet; choosing a location still works.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _useGps() async {
    if (_busy != null) return;
    setState(() {
      _busy = 'gps';
      _error = null;
    });
    try {
      final manager = ref.read(locationManagerProvider);
      if (!await manager.refresh(force: true)) {
        throw StateError('Location unavailable');
      }
      await _placeSaved(manager, fallback: {'manual': false});
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't find your location. Turn on "
            'location and internet, or choose a city.');
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _chooseCity(Map<String, dynamic> city) async {
    if (_busy != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = 'city';
      _error = null;
    });
    try {
      final manager = ref.read(locationManagerProvider);
      await manager.selectCity(city);
      await _placeSaved(manager, fallback: {...city, 'manual': true});
    } catch (_) {
      if (mounted)
        setState(() => _error = "Couldn't save this city. Try again.");
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Reloads a just-saved location for its zone and its region's defaults.
  /// The location is saved even if that fails.
  Future<void> _placeSaved(
    LocationManager manager, {
    required Map<String, dynamic> fallback,
  }) async {
    Map<String, dynamic> saved;
    try {
      saved = await manager.load();
    } catch (_) {
      saved = fallback;
    }
    if (!mounted) return;
    setState(() {
      _place = saved;
      _searchOpen = false;
    });
  }

  Future<void> _finish() async {
    final madhab = _madhab;
    if (madhab == null || _busy != null) return;
    setState(() {
      _busy = 'finish';
      _error = null;
    });
    try {
      await ref
          .read(locationManagerProvider)
          .completeSetup(method: _method, madhab: madhab);
      await _goHome();
    } catch (error) {
      if (mounted) {
        final cause = error is DioException ? error.error : error;
        setState(() => _error = cause is ValidationException
            ? cause.message
            : "Couldn't save your settings. Check your connection, then try "
                'again.');
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Home reads the fresh status first, or it would send the user back here.
  Future<void> _goHome() async {
    final status = await ref.refresh(prayerStatusProvider.future);
    if (!status.setupComplete) throw StateError('Setup not saved');
    ref.invalidate(homeMonthDaysProvider);
    ref.invalidate(statsNotifierProvider);
    if (mounted) context.go('/home');
  }

  Future<void> _logout() async {
    if (_busy != null) return;
    setState(() => _busy = 'logout');
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(authNotifierProvider.notifier).logout();
      if (mounted) context.go('/login');
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not log out. Try again.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _back() {
    if (_step == 0 || _busy != null) return;
    setState(() {
      _step--;
      _error = null;
    });
  }

  void _next() {
    if (_step == _stepCount - 1) {
      _finish();
      return;
    }
    setState(() {
      _step++;
      _error = null;
    });
  }

  bool get _canContinue {
    if (_busy != null || _loading) return false;
    return switch (_step) {
      0 => _place != null,
      1 => true,
      _ => _madhab != null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final sky = SkyTheme.forPrayer(null);
    final wash = Color.lerp(
      Color.lerp(sky.top, sky.horizon, 0.5),
      Colors.white,
      0.82,
    )!;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [wash, Color.lerp(wash, Colors.white, 0.6)!],
              stops: const [0, 0.5],
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _topBar(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: ListView(
                      // A new list per step, so each starts at the top.
                      key: ValueKey(_step),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      children: switch (_step) {
                        0 => _locationStep(),
                        1 => _methodStep(),
                        _ => _asrStep(),
                      },
                    ),
                  ),
                ),
                _bottomBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 0),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: _step > 0
                ? IconButton(
                    onPressed: _busy == null ? _back : null,
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: AppColors.ink,
                    tooltip: 'Back',
                  )
                : null,
          ),
          Expanded(
            child: Semantics(
              label: 'Step ${_step + 1} of $_stepCount',
              excludeSemantics: true,
              child: Row(
                children: [
                  for (var i = 0; i < _stepCount; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _step ? AppColors.ink : AppColors.track,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _busy == null ? _logout : null,
            style: TextButton.styleFrom(foregroundColor: AppColors.inkSubtle),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }

  List<Widget> _intro(String title, String line) => [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 32,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(line, style: _lineStyle),
        const SizedBox(height: 20),
      ];

  List<Widget> _locationStep() {
    final place = _place;
    final manual = place?['manual'] == true;
    final automatic = place != null && !manual;
    final zone = place?['timezone'] as String?;
    final enabled = _busy == null && !_loading;
    return [
      ..._intro(
        'Where are you?',
        'Prayer times depend on where you are.',
      ),
      _Card(
        children: [
          ModeRow(
            title: "Use my phone's location",
            detail: _busy == 'gps'
                ? 'Finding your location…'
                : automatic
                    ? 'Found${zone == null ? '' : ', in ${zoneLabel(zone)} time'}. '
                        'Times follow you as you travel.'
                    : 'Times follow you as you travel.',
            selected: automatic,
            busy: _busy == 'gps',
            onTap: enabled ? _useGps : null,
          ),
          Container(height: 1, color: AppColors.cardBorder),
          ModeRow(
            title: 'Choose a city',
            detail: manual
                ? (place?['name'] as String? ?? 'City saved.')
                : "For fixed times, or if you'd rather not share your "
                    'location.',
            selected: manual,
            busy: false,
            onTap: enabled
                ? () => setState(() => _searchOpen = !_searchOpen)
                : null,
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
            child: _searchOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: CitySearch(
                      enabled: enabled,
                      autofocus: true,
                      onChoose: _chooseCity,
                      status: _busy == 'city' ? 'Saving city…' : null,
                    ),
                  )
                : const SizedBox(),
          ),
        ],
      ),
    ];
  }

  List<Widget> _methodStep() {
    final region = methodById(_place?['region_method'] as String?);
    return [
      ..._intro(
        'Calculation method',
        'Methods differ mostly in when Fazr and Isha begin. If you are not '
            'sure, keep the one for your region.',
      ),
      _Card(
        children: [
          ChoiceRow(
            name: 'For your region',
            detail: region == null
                ? 'Changes if you move.'
                : 'Uses ${region.name} here, and changes if you move.',
            selected: _method == null,
            onTap: () => setState(() => _method = null),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1, color: AppColors.cardBorder),
          ),
          for (final method in calculationMethods)
            ChoiceRow(
              name: method.name,
              detail: method.detail,
              selected: _method == method.id,
              onTap: () => setState(() => _method = method.id),
            ),
        ],
      ),
    ];
  }

  List<Widget> _asrStep() {
    final common = _place?['region_madhab'] as String?;
    return [
      ..._intro(
        'Asr time',
        'Schools differ on when Asr begins. Choose the one you follow.',
      ),
      _Card(
        children: [
          for (final option in asrOptions)
            ChoiceRow(
              name: option.name,
              detail: option.detail,
              note: option.id == common ? 'Common in your area' : null,
              selected: _madhab == option.id,
              onTap: () => setState(() => _madhab = option.id),
            ),
        ],
      ),
      const SizedBox(height: 16),
      const Text(
        'You can change any of this later on the Location page.',
        style: TextStyle(
          fontFamily: AppFonts.text,
          fontSize: 13,
          color: AppColors.inkMuted,
        ),
      ),
    ];
  }

  Widget _bottomBar() {
    final last = _step == _stepCount - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: AppFonts.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: Color(0xFFA33327),
                  ),
                ),
              ),
            ),
          FilledButton(
            onPressed: _canContinue ? _next : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.track,
              disabledForegroundColor: AppColors.inkMuted,
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _busy == 'finish'
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(last ? 'Finish setup' : 'Continue'),
          ),
        ],
      ),
    );
  }
}

const _lineStyle = TextStyle(
  fontFamily: AppFonts.text,
  fontSize: 15,
  color: AppColors.inkSubtle,
  height: 1.4,
);

class _Card extends StatelessWidget {
  final List<Widget> children;

  const _Card({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
