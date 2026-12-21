import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_id.dart';
import 'text_length.dart';

part 'new_preset.freezed.dart';
part 'new_preset.g.dart';

/// Body of `POST /presets`: saves the current state of [devices].
@freezed
abstract class NewPreset with _$NewPreset {
  const factory NewPreset({
    /// 1–64 characters.
    required String name,

    /// At least one.
    required List<DeviceId> devices,
  }) = _NewPreset;

  factory NewPreset.fromJson(Map<String, dynamic> json) =>
      _$NewPresetFromJson(json);
}

bool isValidPresetName(String name) => isLengthWithin(name, 1, 64);
