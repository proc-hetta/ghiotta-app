import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_result.dart';

part 'applied_preset.freezed.dart';
part 'applied_preset.g.dart';

/// Response of `POST /presets/{id}/apply`.
@freezed
abstract class AppliedPreset with _$AppliedPreset {
  const factory AppliedPreset({required List<DeviceResult> results}) =
      _AppliedPreset;

  factory AppliedPreset.fromJson(Map<String, dynamic> json) =>
      _$AppliedPresetFromJson(json);
}
