import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/light_color.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/choices.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/value_slider.dart';
import 'package:ghiotta_app/widgets/smart_device_avatar.dart';
import 'package:material_ui/material_ui.dart';

/// Brightness, colours and effects.
class LightControls extends StatelessWidget {
  final DeviceState device;
  final ValueChanged<DeviceAction> act;

  const LightControls({super.key, required this.device, required this.act});

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final isOn = device.on ?? false;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (device.can(.setBrightness))
          ValueSlider(
            icon: Icons.brightness_6_outlined,
            label: t.brightness,
            value: device.brightness?.toDouble(),
            min: 1,
            max: 100,
            format: (value) => t.percent(value: value.round()),
            onChosen: (value) => act(.setBrightness(brightness: value.round())),
          ),
        if (device.colorTemperature case final temperature?
            when device.can(.setColorTemperature) &&
                temperature.minKelvin < temperature.maxKelvin)
          ValueSlider(
            icon: Icons.thermostat_auto,
            label: t.colorTemperature,
            value: temperature.kelvin.toDouble(),
            min: temperature.minKelvin.toDouble(),
            max: temperature.maxKelvin.toDouble(),
            // Lights count in mireds, which are coarser.
            tolerance: 100,
            format: (value) => t.kelvin(value: _tens(value)),
            track: [
              for (var i = 0; i <= 4; i++)
                colorFromKelvin(
                  temperature.minKelvin +
                      (temperature.maxKelvin - temperature.minKelvin) * i ~/ 4,
                ),
            ],
            onChosen: (value) =>
                act(.setColorTemperature(kelvin: _tens(value))),
          ),
        if (device.can(.setColorHs) || device.can(.setColorXy))
          _ColorSliders(device: device, act: act),
        if (device.can(.setColorLoop) || device.can(.triggerEffect))
          Choices(
            label: t.effects,
            children: [
              if (device.can(.setColorLoop))
                FilterChip(
                  avatar: const Icon(Icons.autorenew),
                  showCheckmark: false,
                  label: Text(t.colorLoop),
                  selected: device.colorLoop ?? false,
                  // It couldn't be seen, but can still be stopped.
                  onSelected: isOn || (device.colorLoop ?? false)
                      ? (active) => act(.setColorLoop(active: active))
                      : null,
                ),
              if (device.can(.triggerEffect))
                for (final (effect, icon, label) in [
                  (IdentifyEffect.blink, Icons.flare, t.blink),
                  (IdentifyEffect.breathe, Icons.waves, t.breathe),
                ])
                  ActionChip(
                    avatar: Icon(icon),
                    label: Text(label),
                    onPressed: () => act(.triggerEffect(effect: effect)),
                  ),
            ],
          ),
      ],
    );
  }

  static int _tens(double value) => (value / 10).round() * 10;
}

class _ColorSliders extends StatefulWidget {
  final DeviceState device;
  final ValueChanged<DeviceAction> act;

  const _ColorSliders({required this.device, required this.act});

  @override
  State<_ColorSliders> createState() => _ColorSlidersState();
}

class _ColorSlidersState extends State<_ColorSliders> {
  /// The last hue seen: greys and whites have none.
  double _hue = 0;

  HSVColor get _current {
    final device = widget.device;
    // The white of a light in colour temperature mode is no colour at all.
    final color = switch (device.color) {
      DeviceColorHs() || DeviceColorXy() => device.lightColor,
      _ => null,
    };
    if (color == null) return HSVColor.fromAHSV(1, _hue, 0, 1);
    final hsv = HSVColor.fromColor(color);
    if (hsv.saturation > 0.02) _hue = hsv.hue;
    return hsv.withHue(_hue);
  }

  void _send(double hue, double saturation) {
    _hue = hue;
    final color = HSVColor.fromAHSV(1, hue, saturation, 1);
    // Not every light with colours takes hues.
    if (widget.device.can(.setColorHs)) {
      widget.act(
        .setColorHs(hue: hue.round(), saturation: (saturation * 100).round()),
      );
    } else {
      final (x, y) = xyFromColor(color.toColor());
      widget.act(.setColorXy(x: x, y: y));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final current = _current;
    return Column(
      children: [
        ValueSlider(
          icon: Icons.palette_outlined,
          label: t.color,
          value: current.hue,
          min: 0,
          max: 360,
          tolerance: 8,
          track: rainbow,
          // From white, a hue alone would change nothing.
          onChosen: (hue) =>
              _send(hue, current.saturation < 0.05 ? 1 : current.saturation),
        ),
        ValueSlider(
          icon: Icons.opacity,
          label: t.saturation,
          value: current.saturation * 100,
          min: 0,
          max: 100,
          tolerance: 5,
          format: (value) => t.percent(value: value.round()),
          track: [
            Colors.white,
            HSVColor.fromAHSV(1, current.hue, 1, 1).toColor(),
          ],
          onChosen: (saturation) => _send(current.hue, saturation / 100),
        ),
      ],
    );
  }
}
