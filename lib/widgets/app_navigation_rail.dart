import 'package:flutter/material.dart';

import '../l10n/ui_text.dart';
import '../theme/app_palette.dart';
import 'app_logo.dart';

class AppNavigationItem {
  const AppNavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final Widget label;
  final IconData icon;
  final IconData selectedIcon;
}

class AppNavigationRail extends StatelessWidget {
  const AppNavigationRail({
    required this.extended,
    required this.selectedIndex,
    required this.destinations,
    required this.onDestinationSelected,
    super.key,
  });

  final bool extended;
  final int selectedIndex;
  final List<AppNavigationItem> destinations;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.navy,
      child: SizedBox(
        width: extended ? 248 : 78,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(extended ? 22 : 14, 20, 14, 24),
                child: Align(
                  alignment: extended ? Alignment.centerLeft : Alignment.center,
                  child: AppLogo(
                    variant: extended
                        ? AppLogoVariant.lockupWhite
                        : AppLogoVariant.markWhite,
                    height: extended ? 42 : 40,
                  ),
                ),
              ),
              for (var index = 0; index < destinations.length; index++)
                _NavigationItem(
                  item: destinations[index],
                  extended: extended,
                  selected: index == selectedIndex,
                  onPressed: () => onDestinationSelected(index),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({
    required this.selectedIndex,
    required this.destinations,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final List<AppNavigationItem> destinations;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.navy,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth / destinations.length)
                .clamp(70.0, 100.0)
                .toDouble();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: constraints.maxWidth,
                  minHeight: 68,
                ),
                child: Row(
                  mainAxisAlignment: destinations.length <= 4
                      ? MainAxisAlignment.spaceEvenly
                      : MainAxisAlignment.start,
                  children: [
                    for (var index = 0; index < destinations.length; index++)
                      _BottomNavigationItem(
                        item: destinations[index],
                        selected: selectedIndex == index,
                        width: itemWidth,
                        onPressed: () => onDestinationSelected(index),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BottomNavigationItem extends StatelessWidget {
  const _BottomNavigationItem({
    required this.item,
    required this.selected,
    required this.width,
    required this.onPressed,
  });

  final AppNavigationItem item;
  final bool selected;
  final double width;
  final VoidCallback onPressed;

  String _plainLabel(BuildContext context) {
    final label = item.label;
    if (label is LocalizedText) {
      return translateUiText(label.data ?? '', Localizations.localeOf(context));
    }
    if (label is Text) return label.data ?? '';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final label = _plainLabel(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          child: Material(
            color: selected ? AppPalette.teal : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(9),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? item.selectedIcon : item.icon,
                      size: 18,
                      color: selected
                          ? AppPalette.tealInk
                          : AppPalette.navMuted,
                    ),
                    const SizedBox(height: 3),
                    DefaultTextStyle(
                      style: TextStyle(
                        color: selected
                            ? AppPalette.tealInk
                            : AppPalette.navMuted,
                        fontSize: 10,
                        height: 1.15,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                      child: item.label,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.item,
    required this.extended,
    required this.selected,
    required this.onPressed,
  });

  final AppNavigationItem item;
  final bool extended;
  final bool selected;
  final VoidCallback onPressed;

  String _plainLabel(BuildContext context) {
    final label = item.label;
    if (label is LocalizedText) {
      return translateUiText(label.data ?? '', Localizations.localeOf(context));
    }
    if (label is Text) return label.data ?? '';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final label = _plainLabel(context);
    final button = Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Material(
          color: selected ? AppPalette.teal : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: extended
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  const SizedBox(width: 11),
                  Icon(
                    selected ? item.selectedIcon : item.icon,
                    size: 20,
                    color: selected ? AppPalette.tealInk : AppPalette.navMuted,
                  ),
                  if (extended) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: DefaultTextStyle(
                        style: TextStyle(
                          color: selected
                              ? AppPalette.tealInk
                              : AppPalette.navMuted,
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        child: item.label,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else
                    const SizedBox(width: 11),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Tooltip(
      message: extended ? '' : label,
      excludeFromSemantics: true,
      child: button,
    );
  }
}
