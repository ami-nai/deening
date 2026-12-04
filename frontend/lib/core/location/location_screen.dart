import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/prayers/ui/providers/prayer_provider.dart';
import '../../features/stats/ui/providers/stats_provider.dart';
import '../../shared/theme/app_colors.dart';
import 'location_sync.dart';

class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});
  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  Map<String, dynamic>? _saved;
  List<Map<String, dynamic>> _cities = [];
  bool _loading = true;
  bool _busy = false;
  bool _success = false;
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
          _message =
              'Could not load your location. Check your connection and retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    if (_busy || _loading) return;
    if (_query.text.trim().length < 3) {
      setState(() => _searchMessage = 'Enter at least three characters.');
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
                'No matches. Try a nearby city or add the country.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => _searchMessage = 'Search is unavailable. Please try again.');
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
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.location_on_rounded,
                  size: 40, color: AppColors.ink),
              const SizedBox(height: 16),
              Text(city['name'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink)),
              const SizedBox(height: 8),
              Text(city['timezone'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.inkSubtle)),
              const SizedBox(height: 16),
              const Text(
                  'Prayer times will use this city. It stays selected until you change it or switch to automatic location.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: _buttonStyle,
                  child: const Text('Use this city')),
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
            ]),
      )),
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
        saved = {...city, 'manual': true};
      }
      if (!mounted) return;
      ref.invalidate(prayerStatusProvider);
      ref.invalidate(homeMonthCountProvider);
      ref.invalidate(statsNotifierProvider);
      setState(() {
        _saved = saved;
        _cities = [];
        _query.clear();
        _searchMessage = null;
        _success = true;
        _message = city == null
            ? 'Automatic location updated.'
            : 'Location changed to ${city['name']}.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = city == null
            ? 'Could not get your location. Check GPS, permission and internet, or choose a city. Your saved location is still in use.'
            : 'Could not save this city. Your saved location is still in use. Please retry.');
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
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)));

  Widget _panel(Widget child) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.cardBorder)),
      child: child);

  Widget _feedback(String text, {bool success = false}) => Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: success ? const Color(0xFFE8F5EF) : const Color(0xFFFFF0ED),
            borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(success ? Icons.check_circle_rounded : Icons.error_outline,
              color:
                  success ? const Color(0xFF176648) : const Color(0xFFA33327)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: success
                          ? const Color(0xFF176648)
                          : const Color(0xFFA33327),
                      fontWeight: FontWeight.w600))),
        ]),
      ));

  @override
  Widget build(BuildContext context) {
    final manual = _saved?['manual'] == true;
    final known =
        _saved?['latitude'] != null || _saved?['detailsPending'] == true;
    final enabled = !_busy && !_loading;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
          title: const Text('Location',
              style: TextStyle(fontWeight: FontWeight.w700)),
          backgroundColor: AppColors.canvas,
          foregroundColor: AppColors.ink,
          surfaceTintColor: Colors.transparent),
      body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            if (_message != null) _feedback(_message!, success: _success),
            Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [AppColors.ink, Color(0xFF263E60)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(28)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: const Color(0xFF385370),
                                borderRadius: BorderRadius.circular(16)),
                            child: Icon(
                                manual
                                    ? Icons.location_city_rounded
                                    : Icons.my_location_rounded,
                                color: AppColors.accentEnd,
                                size: 28)),
                        const SizedBox(width: 12),
                        const Expanded(
                            child: Text('CURRENT LOCATION',
                                style: TextStyle(
                                    color: Color(0xFFD3E2F3),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2))),
                      ]),
                      const SizedBox(height: 20),
                      if (_loading)
                        const LinearProgressIndicator(
                            color: AppColors.accentEnd,
                            backgroundColor: Color(0xFF385370))
                      else ...[
                        Text(
                            known
                                ? (manual
                                    ? (_saved?['name'] ?? 'Selected city')
                                    : 'Device location')
                                : (_saved == null
                                    ? 'Location unavailable'
                                    : 'Choose your location'),
                            style: const TextStyle(
                                fontSize: 25,
                                height: 1.2,
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        if (_saved?['timezone'] != null && known)
                          Text(
                              (_saved!['timezone'] as String)
                                  .replaceAll('_', ' '),
                              style: const TextStyle(color: Color(0xFFD3E2F3))),
                        const SizedBox(height: 16),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          _badge(manual ? Icons.push_pin_outlined : Icons.sync,
                              manual ? 'City selected' : 'Automatic'),
                          if (known)
                            _badge(Icons.check_circle_outline, 'In use'),
                        ]),
                        const SizedBox(height: 12),
                        Text(
                            known
                                ? (manual
                                    ? 'Fixed to this city until you change it.'
                                    : 'Updates when needed as you travel.')
                                : 'Set a location to get local prayer times.',
                            style: const TextStyle(
                                color: Color(0xFFD3E2F3), fontSize: 13)),
                        if (_saved == null)
                          TextButton(
                              onPressed: enabled ? _load : null,
                              style: TextButton.styleFrom(
                                  foregroundColor: AppColors.accentEnd),
                              child: const Text('Retry loading')),
                      ],
                    ])),
            const SizedBox(height: 24),
            _panel(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Icon(Icons.gps_fixed, color: AppColors.ink),
                    SizedBox(width: 10),
                    Expanded(
                        child: Text('Use my phone',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)))
                  ]),
                  const SizedBox(height: 8),
                  const Text('Find your location with GPS.',
                      style: TextStyle(color: AppColors.inkSubtle)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                      onPressed: enabled ? () => _save() : null,
                      style: _buttonStyle,
                      icon: _operation == 'gps'
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location, size: 18),
                      label: Text(_operation == 'gps'
                          ? 'Finding your location…'
                          : manual
                              ? 'Use automatic location'
                              : 'Refresh location')),
                ])),
            const SizedBox(height: 16),
            _panel(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Icon(Icons.travel_explore, color: AppColors.ink),
                    SizedBox(width: 10),
                    Expanded(
                        child: Text('Choose a city',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)))
                  ]),
                  const SizedBox(height: 8),
                  const Text('Useful when GPS is unavailable.',
                      style: TextStyle(color: AppColors.inkSubtle)),
                  const SizedBox(height: 16),
                  TextField(
                      controller: _query,
                      enabled: enabled,
                      maxLength: 100,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      onChanged: (_) => setState(() {
                            _cities = [];
                            _searchMessage = null;
                          }),
                      decoration: InputDecoration(
                          labelText: 'City',
                          hintText: 'Dhaka, Bangladesh',
                          counterText: '',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: AppColors.canvas,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.cardBorder)))),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                      onPressed: enabled ? _search : null,
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14))),
                      icon: _operation == 'search'
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.search, size: 18),
                      label: Text(_operation == 'search'
                          ? 'Searching…'
                          : 'Search cities')),
                  if (_searchMessage != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Semantics(
                            liveRegion: true,
                            child: Text(_searchMessage!,
                                style: const TextStyle(
                                    color: AppColors.inkSubtle)))),
                  if (_cities.isNotEmpty)
                    const Padding(
                        padding: EdgeInsets.only(top: 20, bottom: 8),
                        child: Text('SELECT A CITY',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkSubtle,
                                letterSpacing: 1))),
                  for (final city in _cities)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.location_on_outlined,
                            color: AppColors.inkSubtle),
                        title: Text(city['name'] as String,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink)),
                        subtitle: Text(city['timezone'] as String),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: enabled ? () => _chooseCity(city) : null),
                  if (_operation == 'city')
                    const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: Text('Saving city…'))),
                ])),
            const SizedBox(height: 24),
            const Text('City search by Open-Meteo · GeoNames',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.inkSubtle)),
          ]),
    );
  }

  Widget _badge(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: const Color(0xFF385370),
            borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.accentEnd),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12))
        ]),
      );
}
