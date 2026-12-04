import 'package:flutter/material.dart';

/// Nupe heritage palette: gold, deep green and warm black.
class NupeColors {
  NupeColors._();

  static const gold = Color(0xFFC9962B);
  static const goldBright = Color(0xFFD9A93D);
  static const goldSoft = Color(0xFFF2D27A);
  static const goldDeep = Color(0xFFB9851F);
  static const green = Color(0xFF389F38);
  static const greenDeep = Color(0xFF0E4D2C);
  static const greenGlow = Color(0xFF1F8A4C);
  static const black = Color(0xFF070605);
  static const surface = Color(0xFF15120D);
  static const ink = Color(0xFF1A1206); // text on gold

  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF5D784), goldBright, goldDeep],
    stops: [0, 0.55, 1],
  );

  static const goldTextGradient = LinearGradient(colors: [Color(0xFFF7DD8F), goldBright, Color(0xFFB97A17)]);
}
