// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_id.dart';

part 'preset_change.freezed.dart';
part 'preset_change.g.dart';

/// Body of `PATCH /presets/{id}`: only the fields given change. New [devices] are captured again from their current state.
@freezed
abstract class PresetChange with _$PresetChange {
  @JsonSerializable(includeIfNull: false)
  const factory PresetChange({
    /// 1–64 characters.
    String? name,

    /// At least one.
    List<DeviceId>? devices,
  }) = _PresetChange;

  factory PresetChange.fromJson(Map<String, dynamic> json) =>
      _$PresetChangeFromJson(json);
}
