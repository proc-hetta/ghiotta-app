import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:uuid/validation.dart';

part 'add_authorized_device.freezed.dart';

/// Without toString, since events are logged and the code is a token.
@Freezed(toStringOverride: false)
sealed class AddAuthorizedDeviceEvent with _$AddAuthorizedDeviceEvent {
  const factory AddAuthorizedDeviceEvent.codeScanned(String code) =
      AddAuthorizedDeviceCodeScanned;

  const factory AddAuthorizedDeviceEvent.scanRequested() =
      AddAuthorizedDeviceScanRequested;

  const factory AddAuthorizedDeviceEvent.submitted({
    required String name,
    required bool admin,
  }) = AddAuthorizedDeviceSubmitted;
}

/// The token is deliberately not here, since states are logged.
@freezed
sealed class AddAuthorizedDeviceState with _$AddAuthorizedDeviceState {
  /// [isInvalid] tells that the last code scanned isn't a token.
  const factory AddAuthorizedDeviceState.scanning({
    @Default(false) bool isInvalid,
  }) = AddAuthorizedDeviceScanning;

  const factory AddAuthorizedDeviceState.editing({
    @Default(false) bool isSaving,
    Object? error,
  }) = AddAuthorizedDeviceEditing;

  const factory AddAuthorizedDeviceState.added(AuthorizedDevice device) =
      AddAuthorizedDeviceAdded;
}

/// Registers a device from the QR code it shows, which holds its token.
class AddAuthorizedDeviceBloc
    extends Bloc<AddAuthorizedDeviceEvent, AddAuthorizedDeviceState>
    with ErrorReporting {
  final ApiRepo apiRepo;
  String? _token;

  AddAuthorizedDeviceBloc({required this.apiRepo})
    : super(const AddAuthorizedDeviceState.scanning()) {
    on<AddAuthorizedDeviceCodeScanned>(_onCodeScanned);
    on<AddAuthorizedDeviceScanRequested>(_onScanRequested);
    on<AddAuthorizedDeviceSubmitted>(_onSubmitted, transformer: droppable());
  }

  void _onCodeScanned(
    AddAuthorizedDeviceCodeScanned event,
    Emitter<AddAuthorizedDeviceState> emit,
  ) {
    // The camera may report the same code several times.
    if (state is! AddAuthorizedDeviceScanning) return;
    final code = event.code.trim();
    if (UuidValidation.isValidUUID(fromString: code)) {
      _token = code;
      emit(const AddAuthorizedDeviceState.editing());
    } else {
      emit(const AddAuthorizedDeviceState.scanning(isInvalid: true));
    }
  }

  void _onScanRequested(
    AddAuthorizedDeviceScanRequested event,
    Emitter<AddAuthorizedDeviceState> emit,
  ) {
    _token = null;
    emit(const AddAuthorizedDeviceState.scanning());
  }

  Future<void> _onSubmitted(
    AddAuthorizedDeviceSubmitted event,
    Emitter<AddAuthorizedDeviceState> emit,
  ) async {
    final token = _token;
    if (token == null) return;
    emit(const AddAuthorizedDeviceState.editing(isSaving: true));
    try {
      final device = await apiRepo.client.createAuthorizedDevice(
        NewAuthorizedDevice(name: event.name, admin: event.admin, token: token),
      );
      emit(AddAuthorizedDeviceState.added(device));
    } catch (error, stackTrace) {
      report(error, stackTrace);
      emit(AddAuthorizedDeviceState.editing(error: error));
    }
  }
}
