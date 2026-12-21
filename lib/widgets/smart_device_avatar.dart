import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/light_color.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

/// What a smart device is, on the colour of its light, with a badge while an
/// effect is running.
class SmartDeviceAvatar extends StatelessWidget {
  final DeviceState device;

  /// What it is being switched to.
  final bool? switchingTo;

  const SmartDeviceAvatar({super.key, required this.device, this.switchingTo});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLit = (switchingTo ?? device.on ?? false) && device.online;
    final light = isLit ? device.lightColor : null;
    final foreground = switch (light) {
      null when isLit => colors.onPrimaryContainer,
      null when device.online => colors.onSurfaceVariant,
      null => theme.disabledColor,
      final light =>
        ThemeData.estimateBrightnessForColor(light) == Brightness.dark
            ? Colors.white
            : Colors.black87,
    };
    return Stack(
      clipBehavior: .none,
      children: [
        Tooltip(
          message: device.kindName(context.t),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: .circle,
              color:
                  light ??
                  (isLit
                      ? colors.primaryContainer
                      : colors.surfaceContainerHighest),
              // Or white light would vanish in the light theme.
              border: light == null
                  ? null
                  : Border.all(color: colors.outlineVariant),
            ),
            child: Icon(device.icon(on: switchingTo), color: foreground),
          ),
        ),
        if (isLit && (device.colorLoop ?? false))
          const Positioned(right: -6, bottom: -4, child: _EffectBadge()),
      ],
    );
  }
}

class _EffectBadge extends StatelessWidget {
  const _EffectBadge();

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.t.smartDevices.colorLoop,
    child: Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: .circle,
        gradient: const SweepGradient(colors: rainbow),
        border: Border.all(
          color: Theme.of(context).colorScheme.surface,
          width: 2,
        ),
      ),
      child: const Icon(
        Icons.autorenew,
        size: 14,
        color: Colors.white,
        shadows: [Shadow(blurRadius: 2)],
      ),
    ),
  );
}

/// Every hue, back to the first.
const rainbow = [
  Color(0xFFFF0000),
  Color(0xFFFFFF00),
  Color(0xFF00FF00),
  Color(0xFF00FFFF),
  Color(0xFF0000FF),
  Color(0xFFFF00FF),
  Color(0xFFFF0000),
];
