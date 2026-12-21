import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/widgets/light_color.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('goes to CIE coordinates and back', () {
    for (var hue = 0.0; hue < 360; hue += 30) {
      for (final saturation in [0.3, 1.0]) {
        final color = HSVColor.fromAHSV(1, hue, saturation, 1).toColor();
        final (x, y) = xyFromColor(color);
        final back = colorFromXy(x, y)!;
        for (final (a, b) in [
          (color.r, back.r),
          (color.g, back.g),
          (color.b, back.b),
        ]) {
          expect(b, closeTo(a, 0.02), reason: '$hue° $saturation');
        }
      }
    }
  });

  test('knows the colours of the standard', () {
    // sRGB's own red, and its white.
    final (x, y) = xyFromColor(const Color(0xFFFF0000));
    expect(x, closeTo(0.64, 0.001));
    expect(y, closeTo(0.33, 0.001));
    final white = colorFromXy(0.3127, 0.3290)!;
    expect([white.r, white.g, white.b], everyElement(closeTo(1, 0.01)));
    expect(colorFromXy(0.3, 0), isNull);
  });

  test('is warm at low colour temperatures and cold at high ones', () {
    final warm = colorFromKelvin(2200);
    final cold = colorFromKelvin(9000);
    expect(warm.r, 1);
    expect(warm.b, lessThan(0.5));
    expect(cold.b, 1);
    expect(cold.r, lessThan(0.9));
  });
}
