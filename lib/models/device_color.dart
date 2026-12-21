import 'package:freezed_annotation/freezed_annotation.dart';

part 'device_color.freezed.dart';
part 'device_color.g.dart';

/// The color mode a light is in, tagged by `mode`. In `temperature` mode the
/// value is in [DeviceState.colorTemperature].
@Freezed(
  unionKey: 'mode',
  unionValueCase: FreezedUnionCase.snake,
  fallbackUnion: 'unknown',
)
sealed class DeviceColor with _$DeviceColor {
  /// [hue] 0–360, [saturation] 0–100.
  const factory DeviceColor.hs({required int hue, required int saturation}) =
      DeviceColorHs;

  /// CIE 1931 coordinates, 0–1.
  const factory DeviceColor.xy({required double x, required double y}) =
      DeviceColorXy;

  const factory DeviceColor.temperature() = DeviceColorTemperature;

  /// A color mode added to the server after this app was built.
  const factory DeviceColor.unknown() = DeviceColorUnknown;

  factory DeviceColor.fromJson(Map<String, dynamic> json) =>
      _$DeviceColorFromJson(json);
}
