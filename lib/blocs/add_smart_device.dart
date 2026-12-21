import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';

part 'add_smart_device.freezed.dart';

/// Without toString, since events are logged and hold setup codes and Wi-Fi
/// passwords.
@Freezed(toStringOverride: false)
sealed class AddSmartDeviceEvent with _$AddSmartDeviceEvent {
  const factory AddSmartDeviceEvent.codeScanned(String code) =
      AddSmartDeviceCodeScanned;

  const factory AddSmartDeviceEvent.typingRequested() =
      AddSmartDeviceTypingRequested;

  const factory AddSmartDeviceEvent.scanRequested() =
      AddSmartDeviceScanRequested;

  /// [code] is only for a typed one.
  const factory AddSmartDeviceEvent.submitted({
    String? code,
    required String name,
    WifiCredentials? wifi,
  }) = AddSmartDeviceSubmitted;
}

/// The code is deliberately not here, since states are logged.
@freezed
sealed class AddSmartDeviceState with _$AddSmartDeviceState {
  /// [isInvalid] tells that the last code scanned isn't a Matter one.
  const factory AddSmartDeviceState.scanning({@Default(false) bool isInvalid}) =
      AddSmartDeviceScanning;

  /// [isScanned] tells whether the code is known or has to be typed.
  const factory AddSmartDeviceState.editing({
    required bool isScanned,
    @Default(false) bool isSaving,
    Object? error,
  }) = AddSmartDeviceEditing;

  const factory AddSmartDeviceState.added(CommissionedNode node) =
      AddSmartDeviceAdded;
}

/// Adds a Matter product to the home from its pairing code.
class AddSmartDeviceBloc extends Bloc<AddSmartDeviceEvent, AddSmartDeviceState>
    with ErrorReporting {
  /// How long new lights take to fade, where it can be set.
  static const double fadeSeconds = 0.5;

  final ApiRepo apiRepo;
  final Duration retryDelay;
  String? _scannedCode;

  AddSmartDeviceBloc({
    required this.apiRepo,
    this.retryDelay = const Duration(milliseconds: 500),
  }) : super(const AddSmartDeviceState.scanning()) {
    on<AddSmartDeviceCodeScanned>(_onCodeScanned);
    on<AddSmartDeviceTypingRequested>(_onTypingRequested);
    on<AddSmartDeviceScanRequested>(_onScanRequested);
    on<AddSmartDeviceSubmitted>(_onSubmitted, transformer: droppable());
  }

  void _onCodeScanned(
    AddSmartDeviceCodeScanned event,
    Emitter<AddSmartDeviceState> emit,
  ) {
    // The camera may report the same code several times.
    if (state is! AddSmartDeviceScanning) return;
    final code = event.code.trim();
    if (isValidMatterCode(code)) {
      _scannedCode = code;
      emit(const AddSmartDeviceState.editing(isScanned: true));
    } else {
      emit(const AddSmartDeviceState.scanning(isInvalid: true));
    }
  }

  void _onTypingRequested(
    AddSmartDeviceTypingRequested event,
    Emitter<AddSmartDeviceState> emit,
  ) {
    _scannedCode = null;
    emit(const AddSmartDeviceState.editing(isScanned: false));
  }

  void _onScanRequested(
    AddSmartDeviceScanRequested event,
    Emitter<AddSmartDeviceState> emit,
  ) {
    _scannedCode = null;
    emit(const AddSmartDeviceState.scanning());
  }

  Future<void> _onSubmitted(
    AddSmartDeviceSubmitted event,
    Emitter<AddSmartDeviceState> emit,
  ) async {
    final isScanned = _scannedCode != null;
    final code = _scannedCode ?? event.code?.trim();
    if (code == null) return;
    emit(AddSmartDeviceState.editing(isScanned: isScanned, isSaving: true));
    try {
      final node = await apiRepo.client.commission(
        CommissionRequest(code: code, name: event.name, wifi: event.wifi),
        // Longer than the server looks for the device.
        options: Options(receiveTimeout: const Duration(minutes: 7)),
      );
      await Future.wait(node.devices.map(_smooth));
      emit(AddSmartDeviceState.added(node));
    } catch (error, stackTrace) {
      report(error, stackTrace);
      emit(AddSmartDeviceState.editing(isScanned: isScanned, error: error));
    }
  }

  /// Makes a light fade when switched. It is added even if this fails.
  Future<void> _smooth(DeviceState device) async {
    if (device.kind != DeviceKind.light || !device.can(.setFade)) {
      return;
    }
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        await apiRepo.client.performDeviceAction(
          device.id,
          const DeviceAction.setFade(seconds: fadeSeconds),
        );
        return;
      } on DioException catch (error) {
        // The server may not list the device yet.
        if (error.response?.statusCode != 404) return;
        await Future<void>.delayed(retryDelay);
      }
    }
  }
}
