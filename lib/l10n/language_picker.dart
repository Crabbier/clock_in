import 'package:flutter/material.dart';

class LanguagePicker extends StatelessWidget {
  const LanguagePicker({
    required this.locale,
    required this.onChanged,
    super.key,
    this.compact = false,
  });

  final Locale locale;
  final ValueChanged<Locale> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final selected = const ['en', 'fr', 'es'].contains(locale.languageCode)
        ? locale.languageCode
        : 'en';
    return SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'en', label: Text(compact ? 'EN' : 'English')),
        ButtonSegment(value: 'fr', label: Text(compact ? 'FR' : 'Français')),
        ButtonSegment(value: 'es', label: Text(compact ? 'ES' : 'Español')),
      ],
      selected: {selected},
      showSelectedIcon: false,
      onSelectionChanged: (values) => onChanged(Locale(values.first)),
      style: SegmentedButton.styleFrom(
        visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
        textStyle: TextStyle(
          fontSize: compact ? 11 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
