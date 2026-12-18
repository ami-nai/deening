import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_fonts.dart';
import 'location_sync.dart';

/// A city search: a field, its results, and why there are none. Choosing a
/// result calls [onChoose]; saving it is up to the caller.
class CitySearch extends ConsumerStatefulWidget {
  final bool enabled;
  final bool autofocus;
  final ValueChanged<Map<String, dynamic>> onChoose;

  /// Shown under the results, e.g. while the chosen city is saved.
  final String? status;

  const CitySearch({
    super.key,
    required this.enabled,
    required this.onChoose,
    this.autofocus = false,
    this.status,
  });

  @override
  ConsumerState<CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends ConsumerState<CitySearch> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  List<Map<String, dynamic>> _cities = [];
  bool _searching = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) _focus.requestFocus();
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_searching || !widget.enabled) return;
    if (_query.text.trim().length < 3) {
      setState(() => _message = 'Enter at least three letters.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _message = null;
      _cities = [];
    });
    try {
      final cities =
          await ref.read(locationManagerProvider).search(_query.text);
      if (mounted) {
        setState(() {
          _cities = cities;
          if (cities.isEmpty) {
            _message = 'No matches. Try a nearby city, or add the country.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => _message = 'City search is unavailable. Try again shortly.');
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !_searching;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          focusNode: _focus,
          enabled: widget.enabled,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          onChanged: (_) => setState(() {
            _cities = [];
            _message = null;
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
            suffixIcon: _searching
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
            border: border,
            enabledBorder: border,
            disabledBorder: border,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.ink, width: 1.2),
            ),
          ),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(_message!, style: _lineStyle),
            ),
          ),
        if (_cities.isNotEmpty) const SizedBox(height: 6),
        for (final city in _cities)
          _CityRow(
            name: city['name'] as String,
            zone: zoneLabel(city['timezone'] as String),
            onTap: enabled ? () => widget.onChoose(city) : null,
          ),
        if (widget.status != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(widget.status!, style: _lineStyle),
          ),
      ],
    );
  }
}

const _lineStyle = TextStyle(
  fontFamily: AppFonts.text,
  fontSize: 14,
  color: AppColors.inkSubtle,
  height: 1.35,
);

/// "Asia/Dhaka" reads as "Asia/Dhaka"; "America/New_York" as
/// "America/New York".
String zoneLabel(String zone) => zone.replaceAll('_', ' ');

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
