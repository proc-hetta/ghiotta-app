import 'package:freezed_annotation/freezed_annotation.dart';

import 'preset_entry.dart';

part 'preset.freezed.dart';
part 'preset.g.dart';

/// A saved state of a group of devices.
@freezed
abstract class Preset with _$Preset {
  const factory Preset({
    required int id,
    required String name,
    required List<PresetEntry> devices,
  }) = _Preset;

  factory Preset.fromJson(Map<String, dynamic> json) => _$PresetFromJson(json);
}
