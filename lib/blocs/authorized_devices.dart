import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/error_reporting.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';

part 'authorized_devices.freezed.dart';

@freezed
sealed class AuthorizedDevicesEvent with _$AuthorizedDevicesEvent {
  const factory AuthorizedDevicesEvent.loadRequested() =
      AuthorizedDevicesLoadRequested;

  const factory AuthorizedDevicesEvent.changeRequested(
    int id,
    PatchAuthorizedDevice patch,
  ) = AuthorizedDevicesChangeRequested;

  const factory AuthorizedDevicesEvent.deleteRequested(int id) =
      AuthorizedDevicesDeleteRequested;

  const factory AuthorizedDevicesEvent.actionErrorDismissed() =
      AuthorizedDevicesActionErrorDismissed;
}

@freezed
abstract class AuthorizedDevicesState with _$AuthorizedDevicesState {
  const factory AuthorizedDevicesState({
    /// Null until loaded once.
    List<AuthorizedDevice>? devices,
    @Default(false) bool isLoading,
    Object? loadError,

    /// Whether a change or a deletion is in progress.
    @Default(false) bool isSaving,
    Object? actionError,
  }) = _AuthorizedDevicesState;
}

class AuthorizedDevicesBloc
    extends Bloc<AuthorizedDevicesEvent, AuthorizedDevicesState>
    with ErrorReporting {
  final ApiRepo apiRepo;

  /// Handlers run concurrently: only the result of the last load counts.
  int _lastLoad = 0;

  AuthorizedDevicesBloc({required this.apiRepo})
    : super(const AuthorizedDevicesState(isLoading: true)) {
    on<AuthorizedDevicesLoadRequested>(
      _onLoadRequested,
      transformer: restartable(),
    );
    on<AuthorizedDevicesChangeRequested>(
      _onChangeRequested,
      transformer: sequential(),
    );
    on<AuthorizedDevicesDeleteRequested>(
      _onDeleteRequested,
      transformer: sequential(),
    );
    on<AuthorizedDevicesActionErrorDismissed>(
      (event, emit) => emit(state.copyWith(actionError: null)),
    );

    add(const AuthorizedDevicesLoadRequested());
  }

  Future<void> _onLoadRequested(
    AuthorizedDevicesLoadRequested event,
    Emitter<AuthorizedDevicesState> emit,
  ) => _load(emit);

  Future<void> _onChangeRequested(
    AuthorizedDevicesChangeRequested event,
    Emitter<AuthorizedDevicesState> emit,
  ) => _save(emit, () async {
    final changed = await apiRepo.client.updateAuthorizedDevice(
      event.id,
      event.patch,
    );
    return [
      for (final device in state.devices ?? const <AuthorizedDevice>[])
        device.id == changed.id ? changed : device,
    ];
  });

  Future<void> _onDeleteRequested(
    AuthorizedDevicesDeleteRequested event,
    Emitter<AuthorizedDevicesState> emit,
  ) => _save(emit, () async {
    await apiRepo.client.deleteAuthorizedDevice(event.id);
    return [
      for (final device in state.devices ?? const <AuthorizedDevice>[])
        if (device.id != event.id) device,
    ];
  });

  /// Runs [action], which returns the new devices, then loads them again: a
  /// load in progress may be outdated, and other admins may have made changes.
  Future<void> _save(
    Emitter<AuthorizedDevicesState> emit,
    Future<List<AuthorizedDevice>> Function() action,
  ) async {
    emit(state.copyWith(isSaving: true, actionError: null));
    try {
      final devices = await action();
      emit(state.copyWith(devices: devices, isSaving: false));
    } catch (error, stackTrace) {
      report(error, stackTrace);
      emit(state.copyWith(isSaving: false, actionError: error));
    }
    await _load(emit);
  }

  Future<void> _load(Emitter<AuthorizedDevicesState> emit) async {
    if (emit.isDone) return;
    final load = ++_lastLoad;
    emit(state.copyWith(isLoading: true, loadError: null));
    try {
      final devices = await apiRepo.client.getAuthorizedDevices();
      if (emit.isDone || load != _lastLoad) return;
      emit(state.copyWith(devices: _sorted(devices), isLoading: false));
    } catch (error, stackTrace) {
      report(error, stackTrace);
      if (emit.isDone || load != _lastLoad) return;
      emit(state.copyWith(isLoading: false, loadError: error));
    }
  }

  /// The server's order isn't stable.
  static List<AuthorizedDevice> _sorted(List<AuthorizedDevice> devices) =>
      [...devices]..sort((a, b) => a.id.compareTo(b.id));
}
