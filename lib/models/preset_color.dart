import 'package:freezed_annotation/freezed_annotation.dart';

part 'preset_color.freezed.dart';
part 'preset_color.g.dart';

/// The color a preset restores, tagged by `mode`. Unlike [DeviceColor], the
/// `temperature` variant carries its value.
@Freezed(
  unionKey: 'mode',
  unionValueCase: FreezedUnionCase.snake,
  fallbackUnion: 'unknown',
)
sealed class PresetColor with _$PresetColor {
  const factory PresetColor.temperature({required int kelvin}) =
      PresetColorTemperature;

  /// [hue] 0–360, [saturation] 0–100.
  const factory PresetColor.hs({required int hue, required int saturation}) =
      PresetColorHs;

  /// CIE 1931 coordinates, 0–1.
  const factory PresetColor.xy({required double x, required double y}) =
      PresetColorXy;

  /// A color mode added to the server after this app was built.
  const factory PresetColor.unknown() = PresetColorUnknown;

  factory PresetColor.fromJson(Map<String, dynamic> json) =>
      _$PresetColorFromJson(json);
}
