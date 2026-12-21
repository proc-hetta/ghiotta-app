import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/devices.dart';

part 'edit_preset.freezed.dart';

@freezed
sealed class EditPresetEvent with _$EditPresetEvent {
  const factory EditPresetEvent.feedChanged(DeviceFeed feed) =
      EditPresetFeedChanged;

  const factory EditPresetEvent.submitted({
    required String name,
    required Set<DeviceId> devices,
  }) = EditPresetSubmitted;
}

@freezed
abstract class EditPresetState with _$EditPresetState {
  const factory EditPresetState({
    /// Those that can be saved or are in the preset, by name. Null until known.
    List<DeviceState>? devices,
    @Default(false) bool isSaving,
    @Default(false) bool isSaved,
    Object? error,
  }) = _EditPresetState;
}

/// Saves the current state of some devices, in a new preset or in [preset].
class EditPresetBloc extends Bloc<EditPresetEvent, EditPresetState>
    with ErrorReporting {
  final ApiRepo apiRepo;
  final Preset? preset;
  late final StreamSubscription<DeviceFeed> _feedSubscription;

  EditPresetBloc({
    required this.apiRepo,
    required DevicesRepo devicesRepo,
    this.preset,
  }) : super(const EditPresetState()) {
    on<EditPresetFeedChanged>(_onFeedChanged);
    on<EditPresetSubmitted>(_onSubmitted);

    _feedSubscription = devicesRepo.feed.listen(
      (feed) => add(EditPresetEvent.feedChanged(feed)),
    );
  }

  @override
  Future<void> close() async {
    await _feedSubscription.cancel();
    return super.close();
  }

  void _onFeedChanged(
    EditPresetFeedChanged event,
    Emitter<EditPresetState> emit,
  ) {
    // Without them, saving would silently drop those offline.
    final saved = {
      for (final entry in preset?.devices ?? const <PresetEntry>[]) entry.id,
    };
    emit(
      state.copyWith(
        devices:
            event.feed.devices
                ?.where((d) => d.hasSavableState || saved.contains(d.id))
                .toList()
              ?..sort(compareDevices),
      ),
    );
  }

  Future<void> _onSubmitted(
    EditPresetSubmitted event,
    Emitter<EditPresetState> emit,
  ) async {
    if (state.isSaving || state.isSaved) return;
    emit(state.copyWith(isSaving: true, error: null));
    final EditPresetSubmitted(:name, :devices) = event;
    try {
      if (preset case final preset?) {
        await apiRepo.client.changePreset(
          preset.id,
          PresetChange(
            name: name == preset.name ? null : name,
            devices: devices.toList(),
          ),
        );
      } else {
        await apiRepo.client.createPreset(
          NewPreset(name: name, devices: devices.toList()),
        );
      }
      emit(state.copyWith(isSaving: false, isSaved: true));
    } catch (error, stackTrace) {
      report(error, stackTrace);
      emit(state.copyWith(isSaving: false, error: error));
    }
  }
}

extension SavedDevice on DeviceState {
  /// Whether the server accepts it in a preset now. When offline, its state may
  /// be old.
  bool get canBeSaved => online && hasSavableState;

  bool get hasSavableState => switch (kind) {
    .light || .relay => on != null,
    .cover => position != null || tilt != null,
    .thermostat => on == false || mode != null,
    .fan => on == false || fanMode != null,
    .sensor || .unknown => false,
  };
}
