import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/devices.dart';

part 'presets.freezed.dart';

@freezed
sealed class PresetsEvent with _$PresetsEvent {
  const factory PresetsEvent.feedChanged(DeviceFeed feed) = PresetsFeedChanged;

  const factory PresetsEvent.applyRequested(int id) = PresetsApplyRequested;

  const factory PresetsEvent.renameRequested(int id, String name) =
      PresetsRenameRequested;

  const factory PresetsEvent.deleteRequested(int id) = PresetsDeleteRequested;
}

/// How an action on [preset] went. Never equal to another, so that each is
/// shown.
sealed class PresetOutcome {
  final Preset preset;

  const PresetOutcome(this.preset);
}

class PresetApplied extends PresetOutcome {
  /// Those that didn't follow.
  final List<DeviceId> failed;

  const PresetApplied(super.preset, this.failed);
}

class PresetFailed extends PresetOutcome {
  final Object error;

  const PresetFailed(super.preset, this.error);
}

@freezed
abstract class PresetsState with _$PresetsState {
  const PresetsState._();

  const factory PresetsState({
    /// By name.
    List<Preset>? presets,
    @Default(<DeviceId, DeviceState>{}) Map<DeviceId, DeviceState> devices,
    @Default(true) bool isMatterConnected,
    @Default(false) bool isInterrupted,

    /// Being applied.
    @Default(<int>{}) Set<int> applying,
    PresetOutcome? outcome,
  }) = _PresetsState;

  Preset? find(int id) =>
      presets?.where((preset) => preset.id == id).firstOrNull;
}

/// The presets, kept current by [DevicesRepo].
class PresetsBloc extends Bloc<PresetsEvent, PresetsState> with ErrorReporting {
  final ApiRepo apiRepo;
  late final StreamSubscription<DeviceFeed> _feedSubscription;

  PresetsBloc({required this.apiRepo, required DevicesRepo devicesRepo})
    : super(const PresetsState()) {
    on<PresetsFeedChanged>(_onFeedChanged);
    on<PresetsApplyRequested>(_onApplyRequested);
    on<PresetsRenameRequested>(_onRenameRequested);
    on<PresetsDeleteRequested>(_onDeleteRequested);

    _feedSubscription = devicesRepo.feed.listen(
      (feed) => add(PresetsEvent.feedChanged(feed)),
    );
  }

  @override
  Future<void> close() async {
    await _feedSubscription.cancel();
    return super.close();
  }

  void _onFeedChanged(PresetsFeedChanged event, Emitter<PresetsState> emit) {
    final feed = event.feed;
    emit(
      state.copyWith(
        presets: switch (feed.presets) {
          final presets? => [...presets]..sort(_byName),
          null => null,
        },
        devices: {
          for (final device in feed.devices ?? const <DeviceState>[])
            device.id: device,
        },
        isMatterConnected: feed.isMatterConnected,
        isInterrupted: feed.isInterrupted,
      ),
    );
  }

  Future<void> _onApplyRequested(
    PresetsApplyRequested event,
    Emitter<PresetsState> emit,
  ) async {
    final id = event.id;
    final preset = state.find(id);
    if (preset == null || state.applying.contains(id)) return;
    emit(state.copyWith(applying: {...state.applying, id}));
    PresetOutcome outcome;
    try {
      final applied = await apiRepo.client.applyPreset(
        id,
        // Several commands to a device, each up to 10 seconds.
        options: Options(receiveTimeout: const Duration(minutes: 2)),
      );
      outcome = PresetApplied(preset, [
        for (final result in applied.results)
          if (result.error != null) result.id,
      ]);
    } catch (error, stackTrace) {
      outcome = _failed(preset, error, stackTrace);
    }
    emit(
      state.copyWith(
        applying: {...state.applying}..remove(id),
        outcome: outcome,
      ),
    );
  }

  Future<void> _onRenameRequested(
    PresetsRenameRequested event,
    Emitter<PresetsState> emit,
  ) => _change(
    event.id,
    emit,
    () => apiRepo.client.changePreset(event.id, PresetChange(name: event.name)),
  );

  Future<void> _onDeleteRequested(
    PresetsDeleteRequested event,
    Emitter<PresetsState> emit,
  ) => _change(event.id, emit, () => apiRepo.client.deletePreset(event.id));

  /// What [request] changes comes back with the feed.
  Future<void> _change(
    int id,
    Emitter<PresetsState> emit,
    Future<void> Function() request,
  ) async {
    final preset = state.find(id);
    if (preset == null) return;
    try {
      await request();
    } catch (error, stackTrace) {
      emit(state.copyWith(outcome: _failed(preset, error, stackTrace)));
    }
  }

  PresetFailed _failed(Preset preset, Object error, StackTrace stackTrace) {
    report(error, stackTrace);
    return PresetFailed(preset, error);
  }

  static int _byName(Preset a, Preset b) {
    final order = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return order != 0 ? order : a.id.compareTo(b.id);
  }
}
