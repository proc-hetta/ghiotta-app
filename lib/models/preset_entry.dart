import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_id.dart';
import 'preset_state.dart';

part 'preset_entry.freezed.dart';
part 'preset_entry.g.dart';

/// One device of a preset and the state it is set to.
@freezed
abstract class PresetEntry with _$PresetEntry {
  const factory PresetEntry({
    required DeviceId id,
    required PresetState state,
  }) = _PresetEntry;

  factory PresetEntry.fromJson(Map<String, dynamic> json) =>
      _$PresetEntryFromJson(json);
}
