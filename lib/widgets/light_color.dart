import 'dart:math';

import 'package:ghiotta_app/models/models.dart';
import 'package:material_ui/material_ui.dart';

extension LightColor on DeviceState {
  /// The colour of its light, at full brightness. Null when it can't be known.
  Color? get lightColor => switch (color) {
    DeviceColorHs(:final hue, :final saturation) => HSVColor.fromAHSV(
      1,
      hue.toDouble(),
      saturation / 100,
      1,
    ).toColor(),
    DeviceColorXy(:final x, :final y) => colorFromXy(x, y),
    DeviceColorTemperature() || null => switch (colorTemperature) {
      final temperature? => colorFromKelvin(temperature.kelvin),
      null => null,
    },
    DeviceColorUnknown() => null,
  };
}

/// CIE 1931 coordinates, as the brightest sRGB colour with them.
Color? colorFromXy(double x, double y) {
  if (y <= 0) return null;
  final cx = x / y;
  final cz = (1 - x - y) / y;
  final linear = [
    3.2406 * cx - 1.5372 - 0.4986 * cz,
    -0.9689 * cx + 1.8758 + 0.0415 * cz,
    0.0557 * cx - 0.2040 + 1.0570 * cz,
  ].map((value) => max(value, 0.0)).toList();
  final highest = linear.reduce(max);
  if (highest == 0) return null;
  final [red, green, blue] = [
    for (final value in linear) _gamma(value / highest),
  ];
  return Color.from(alpha: 1, red: red, green: green, blue: blue);
}

(double x, double y) xyFromColor(Color color) {
  final red = _linear(color.r);
  final green = _linear(color.g);
  final blue = _linear(color.b);
  final cx = 0.4124 * red + 0.3576 * green + 0.1805 * blue;
  final cy = 0.2126 * red + 0.7152 * green + 0.0722 * blue;
  final cz = 0.0193 * red + 0.1192 * green + 0.9505 * blue;
  final sum = cx + cy + cz;
  // White, for black.
  return sum == 0 ? (0.3127, 0.3290) : (cx / sum, cy / sum);
}

double _gamma(double value) => value <= 0.0031308
    ? 12.92 * value
    : 1.055 * pow(value, 1 / 2.4).toDouble() - 0.055;

double _linear(double value) => value <= 0.04045
    ? value / 12.92
    : pow((value + 0.055) / 1.055, 2.4).toDouble();

/// Tanner Helland's approximation of a black body's colour.
Color colorFromKelvin(int kelvin) {
  final t = kelvin.clamp(1000, 40000) / 100;
  final red = t <= 66 ? 255.0 : 329.698727446 * pow(t - 60, -0.1332047592);
  final green = t <= 66
      ? 99.4708025861 * log(t) - 161.1195681661
      : 288.1221695283 * pow(t - 60, -0.0755148492);
  final blue = switch (t) {
    >= 66 => 255.0,
    <= 19 => 0.0,
    _ => 138.5177312231 * log(t - 10) - 305.0447927307,
  };
  int byte(double value) => value.clamp(0, 255).round();
  return Color.fromARGB(255, byte(red), byte(green), byte(blue));
}
