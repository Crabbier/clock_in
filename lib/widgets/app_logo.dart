import 'package:flutter/material.dart';

enum AppLogoVariant { markNavy, markWhite, lockupNavy, lockupWhite }

class AppLogo extends StatelessWidget {
  const AppLogo({required this.variant, required this.height, super.key});

  final AppLogoVariant variant;
  final double height;

  String get _asset => switch (variant) {
    AppLogoVariant.markNavy => 'assets/brand/arpeggio-mark-navy.png',
    AppLogoVariant.markWhite => 'assets/brand/arpeggio-mark-white.png',
    AppLogoVariant.lockupNavy => 'assets/brand/arpeggio-lockup-navy.png',
    AppLogoVariant.lockupWhite => 'assets/brand/arpeggio-lockup-white.png',
  };

  String get _semanticLabel =>
      variant == AppLogoVariant.markNavy || variant == AppLogoVariant.markWhite
      ? 'Arpeggio'
      : 'Arpeggio Enterprise Solutions';

  @override
  Widget build(BuildContext context) => Image.asset(
    _asset,
    height: height,
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    semanticLabel: _semanticLabel,
  );
}
