import 'dart:async';
import 'dart:math';

import 'package:bloc/bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/devices.dart';

part 'smart_devices.freezed.dart';

@freezed
sealed class SmartDevicesEvent with _$SmartDevicesEvent {
  const factory SmartDevicesEvent.feedChanged(DeviceFeed feed) =
      SmartDevicesFeedChanged;

  const factory SmartDevicesEvent.switchRequested(DeviceId id, bool on) =
      SmartDevicesSwitchRequested;

  /// For any action but switching.
  const factory SmartDevicesEvent.actionRequested(
    DeviceId id,
    DeviceAction action,
  ) = SmartDevicesActionRequested;

  const factory SmartDevicesEvent.renameRequested(DeviceId id, String name) =
      SmartDevicesRenameRequested;

  /// Removes the whole node, with its other devices.
  const factory SmartDevicesEvent.removeRequested(DeviceId id) =
      SmartDevicesRemoveRequested;
}

/// Why an action on [device] failed. Never equal to another, so that the same
/// failure is shown each time.
sealed class SmartDeviceFailure {
  final DeviceState device;
  final Object error;

  const SmartDeviceFailure(this.device, this.error);
}

class SmartDeviceActionFailed extends SmartDeviceFailure {
  const SmartDeviceActionFailed(super.device, super.error);
}

class SmartDeviceRemovalFailed extends SmartDeviceFailure {
  const SmartDeviceRemovalFailed(super.device, super.error);
}

/// A device that was asked to switch off by itself. Its state doesn't tell.
class SmartDeviceTimer {
  final DeviceId id;
  final int seconds;

  const SmartDeviceTimer(this.id, this.seconds);
}

@freezed
abstract class SmartDevicesState with _$SmartDevicesState {
  const SmartDevicesState._();

  const factory SmartDevicesState({
    /// By name, those without one last.
    List<DeviceState>? devices,
    @Default(true) bool isMatterConnected,
    @Default(false) bool isInterrupted,

    /// What devices are being switched to.
    @Default(<DeviceId, bool>{}) Map<DeviceId, bool> switching,

    /// Nodes being removed.
    @Default(<int>{}) Set<int> removing,
    SmartDeviceFailure? failure,
    SmartDeviceTimer? timer,
  }) = _SmartDevicesState;

  DeviceState? find(DeviceId id) =>
      devices?.where((device) => device.id == id).firstOrNull;
}

/// The smart devices, kept current by [DevicesRepo].
class SmartDevicesBloc extends Bloc<SmartDevicesEvent, SmartDevicesState>
    with ErrorReporting {
  final ApiRepo apiRepo;

  /// How long to wait for a device to report that it was switched.
  final Duration reportTimeout;
  late final StreamSubscription<DeviceFeed> _feedSubscription;

  /// Devices whose switching is in progress.
  final Set<DeviceId> _busy = {};

  SmartDevicesBloc({
    required this.apiRepo,
    required DevicesRepo devicesRepo,
    this.reportTimeout = const Duration(seconds: 5),
  }) : super(const SmartDevicesState()) {
    on<SmartDevicesFeedChanged>(_onFeedChanged);
    on<SmartDevicesSwitchRequested>(_onSwitchRequested);
    on<SmartDevicesActionRequested>(_onActionRequested);
    on<SmartDevicesRenameRequested>(_onRenameRequested);
    on<SmartDevicesRemoveRequested>(_onRemoveRequested);

    _feedSubscription = devicesRepo.feed.listen(
      (feed) => add(SmartDevicesEvent.feedChanged(feed)),
    );
  }

  @override
  Future<void> close() async {
    await _feedSubscription.cancel();
    return super.close();
  }

  void _onFeedChanged(
    SmartDevicesFeedChanged event,
    Emitter<SmartDevicesState> emit,
  ) {
    final feed = event.feed;
    emit(
      state.copyWith(
        devices: switch (feed.devices) {
          final devices? => [...devices]..sort(compareDevices),
          null => null,
        },
        isMatterConnected: feed.isMatterConnected,
        isInterrupted: feed.isInterrupted,
      ),
    );
  }

  /// Sends one command at a time to each device. If the switch is moved again
  /// meanwhile, only its last position counts.
  Future<void> _onSwitchRequested(
    SmartDevicesSwitchRequested event,
    Emitter<SmartDevicesState> emit,
  ) async {
    final id = event.id;
    emit(state.copyWith(switching: {...state.switching, id: event.on}));
    // The handler already running sends it.
    if (!_busy.add(id)) return;
    try {
      bool? sent;
      while (!emit.isDone && state.switching[id] != sent) {
        final on = sent = state.switching[id]!;
        await apiRepo.client.performDeviceAction(
          id,
          on ? const DeviceAction.on() : const DeviceAction.off(),
        );
        await _settle(id, on);
      }
    } catch (error, stackTrace) {
      _fail(id, error, stackTrace, emit);
    } finally {
      _busy.remove(id);
      emit(state.copyWith(switching: {...state.switching}..remove(id)));
    }
  }

  Future<void> _onActionRequested(
    SmartDevicesActionRequested event,
    Emitter<SmartDevicesState> emit,
  ) async {
    try {
      // What it changes comes back with the feed.
      await apiRepo.client.performDeviceAction(event.id, event.action);
      if (event.action case OnForAction(:final seconds)) {
        emit(state.copyWith(timer: SmartDeviceTimer(event.id, seconds)));
      }
    } catch (error, stackTrace) {
      _fail(event.id, error, stackTrace, emit);
    }
  }

  Future<void> _onRenameRequested(
    SmartDevicesRenameRequested event,
    Emitter<SmartDevicesState> emit,
  ) async {
    try {
      // The new name comes back with the feed.
      await apiRepo.client.renameDevice(event.id, DeviceName(name: event.name));
    } catch (error, stackTrace) {
      _fail(event.id, error, stackTrace, emit);
    }
  }

  Future<void> _onRemoveRequested(
    SmartDevicesRemoveRequested event,
    Emitter<SmartDevicesState> emit,
  ) async {
    final nodeId = event.id.nodeId;
    if (state.removing.contains(nodeId)) return;
    emit(state.copyWith(removing: {...state.removing, nodeId}));
    try {
      // Its devices leave with the feed.
      await apiRepo.client.removeNode(nodeId);
    } catch (error, stackTrace) {
      _fail(
        event.id,
        error,
        stackTrace,
        emit,
        describe: SmartDeviceRemovalFailed.new,
      );
    } finally {
      emit(state.copyWith(removing: {...state.removing}..remove(nodeId)));
    }
  }

  /// Waits until the device reports [on] and its light has stopped fading:
  /// some lose their brightness, or ignore the command, when switched again
  /// during a fade.
  Future<void> _settle(DeviceId id, bool on) async {
    bool isReported(SmartDevicesState state) => state.find(id)?.on == on;
    await Future.wait([
      if (state.find(id) case final device?)
        Future<void>.delayed(_fadeOf(device)),
      if (!isReported(state))
        stream
            .firstWhere(isReported, orElse: () => state)
            .timeout(reportTimeout, onTimeout: () => state),
    ]);
  }

  static Duration _fadeOf(DeviceState device) {
    // A light that doesn't tell usually fades for less than a second.
    final seconds =
        device.fadeSeconds ?? (device.has('brightness') ? 1.0 : 0.0);
    if (seconds == 0) return Duration.zero;
    // A switch that doesn't answer for longer would seem broken.
    return Duration(milliseconds: (min(seconds, 5) * 1000).round() + 300);
  }

  void _fail(
    DeviceId id,
    Object error,
    StackTrace stackTrace,
    Emitter<SmartDevicesState> emit, {
    SmartDeviceFailure Function(DeviceState device, Object error) describe =
        SmartDeviceActionFailed.new,
  }) {
    report(error, stackTrace);
    if (state.find(id) case final device?) {
      emit(state.copyWith(failure: describe(device, error)));
    }
  }
}
