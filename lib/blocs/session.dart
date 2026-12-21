import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/blocs/choose_server.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/app_visibility.dart';
import 'package:ghiotta_app/repos/discovery.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:ghiotta_app/repos/server_store.dart';

part 'session.freezed.dart';

@freezed
sealed class SessionEvent with _$SessionEvent {
  const factory SessionEvent.checkRequested() = SessionCheckRequested;

  const factory SessionEvent.serverFound(Server server) = SessionServerFound;

  const factory SessionEvent.networkAccessChanged() =
      SessionNetworkAccessChanged;

  const factory SessionEvent.networkAccessRequested() =
      SessionNetworkAccessRequested;

  const factory SessionEvent.appHidden() = SessionAppHidden;

  const factory SessionEvent.appShown() = SessionAppShown;
}

/// The token is deliberately not here, since states are logged: read it from
/// [ApiRepo.authToken].
@freezed
sealed class SessionState with _$SessionState {
  const factory SessionState.searching() = SessionSearching;

  const factory SessionState.networkDenied() = SessionNetworkDenied;

  const factory SessionState.connecting(Server server) = SessionConnecting;

  const factory SessionState.unauthorized(Server server) = SessionUnauthorized;

  const factory SessionState.authenticated(
    Server server,
    AuthorizedDevice device,
  ) = SessionAuthenticated;

  const factory SessionState.failed(Server server, Object error) =
      SessionFailed;
}

extension SessionStateAdmin on SessionState {
  bool get isAdmin => switch (this) {
    SessionAuthenticated(:final device) => device.admin,
    _ => false,
  };
}

/// Connects to the server that last accepted this device, without waiting for
/// discovery, or else to the first one announced on the local network. Others
/// are only tried when it doesn't answer.
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  final ApiRepo apiRepo;
  final ServerStore serverStore;
  final DiscoveryRepo discoveryRepo;
  final LocalNetworkRepo localNetworkRepo;
  final AppVisibility appVisibility;
  final Duration retryDelay;

  /// How often to look for changes made by an admin, such as new privileges.
  final Duration refreshDelay;
  final Duration checkTimeout;
  late final StreamSubscription<int> _rejectionSubscription;
  late final StreamSubscription<Server?> _serverSubscription;
  late final StreamSubscription<bool?> _networkAccessSubscription;
  late final StreamSubscription<bool> _visibilitySubscription;
  Timer? _checkTimer;

  /// Handlers run concurrently: only the result of the last check counts.
  int _lastCheck = 0;

  SessionBloc({
    required this.apiRepo,
    required this.serverStore,
    required this.discoveryRepo,
    required this.localNetworkRepo,
    required this.appVisibility,
    this.retryDelay = const Duration(seconds: 5),
    this.refreshDelay = const Duration(seconds: 30),
    this.checkTimeout = const Duration(seconds: 10),
  }) : super(switch (apiRepo.server) {
         final server? => SessionState.connecting(server),
         null => const SessionState.searching(),
       }) {
    on<SessionCheckRequested>(_onCheckRequested, transformer: restartable());
    on<SessionServerFound>(_onServerFound, transformer: restartable());
    on<SessionNetworkAccessChanged>(
      _onNetworkAccessChanged,
      transformer: restartable(),
    );
    on<SessionNetworkAccessRequested>(_onNetworkAccessRequested);
    on<SessionAppHidden>(_onAppHidden);
    on<SessionAppShown>(_onAppShown, transformer: restartable());

    _rejectionSubscription = apiRepo.rejectionStream.listen((status) {
      // A 403 only tells something new to an admin.
      if (state case SessionAuthenticated(:final device)
          when status == 401 || device.admin) {
        add(const SessionCheckRequested());
      }
    });
    // Distinct, since the same server is often announced twice in a row.
    _serverSubscription = discoveryRepo.serversStream
        .map(_choose)
        .distinct()
        .listen((server) {
          // A server that disappears is ignored: it may still be reachable.
          if (server != null &&
              (server != apiRepo.server || state is SessionFailed)) {
            add(SessionServerFound(server));
          }
        });

    // The first check reads the current one.
    _networkAccessSubscription = localNetworkRepo.accessStream
        .skip(1)
        .distinct()
        .listen((_) => add(const SessionNetworkAccessChanged()));

    _visibilitySubscription = appVisibility.stream
        .skip(1)
        .listen(
          (isVisible) => add(
            isVisible ? const SessionAppShown() : const SessionAppHidden(),
          ),
        );

    add(const SessionCheckRequested());
  }

  @override
  Future<void> close() async {
    await _rejectionSubscription.cancel();
    await _serverSubscription.cancel();
    await _visibilitySubscription.cancel();
    await _networkAccessSubscription.cancel();
    _checkTimer?.cancel();
    return super.close();
  }

  Future<void> _onCheckRequested(
    SessionCheckRequested event,
    Emitter<SessionState> emit,
  ) {
    if (state is SessionFailed) {
      if (_choose(discoveryRepo.servers) case final server?) {
        apiRepo.setServer(server);
      }
    }
    return _connect(emit);
  }

  Future<void> _onServerFound(
    SessionServerFound event,
    Emitter<SessionState> emit,
  ) {
    apiRepo.setServer(event.server);
    return _connect(emit);
  }

  Future<void> _onNetworkAccessChanged(
    SessionNetworkAccessChanged event,
    Emitter<SessionState> emit,
  ) => _connect(emit);

  Future<void> _onNetworkAccessRequested(
    SessionNetworkAccessRequested event,
    Emitter<SessionState> emit,
  ) => localNetworkRepo.request();

  void _onAppHidden(SessionAppHidden event, Emitter<SessionState> emit) {
    _checkTimer?.cancel();
    // Drops the check in progress, which could only time out.
    _lastCheck++;
  }

  Future<void> _onAppShown(SessionAppShown event, Emitter<SessionState> emit) =>
      _connect(emit);

  Server? _choose(List<DiscoveredServer> announced) => chooseServer(
    [
      for (final DiscoveredServer(:id, :url) in announced)
        if (serverStore.isTrusted((id: id, url: url))) (id: id, url: url),
    ],
    remembered: serverStore.remembered,
    current: apiRepo.server,
    hasFailed: state is SessionFailed,
  );

  Future<void> _connect(Emitter<SessionState> emit) async {
    if (emit.isDone || !appVisibility.isVisible) return;
    final check = ++_lastCheck;
    _checkTimer?.cancel();
    switch (localNetworkRepo.accessStream.value) {
      case null:
        // Until the user answers.
        return;
      case false:
        emit(const SessionState.networkDenied());
        return;
      case true:
        break;
    }
    final server = apiRepo.server;
    if (server == null) {
      emit(const SessionState.searching());
      return;
    }

    // Another check of the same server keeps the current state until it has a
    // result, so that the page shown doesn't flicker.
    final isSameServer = switch (state) {
      SessionAuthenticated(server: final current) ||
      SessionUnauthorized(server: final current) ||
      SessionFailed(server: final current) => current == server,
      _ => false,
    };
    if (!isSameServer) emit(SessionState.connecting(server));
    final result = await _check(server);
    if (emit.isDone || check != _lastCheck) return;
    // The pages tell by themselves that the server doesn't answer: a session
    // only ends when the server says so.
    if (result is! SessionFailed || state is! SessionAuthenticated) {
      emit(result);
    }
    _scheduleCheck();
    if (result is SessionAuthenticated) await serverStore.remember(server);
  }

  /// Checks again later, since the app isn't told when an admin changes this
  /// device or when the server comes back.
  void _scheduleCheck() {
    _checkTimer?.cancel();
    final delay = state is SessionAuthenticated ? refreshDelay : retryDelay;
    _checkTimer = Timer(delay, () {
      if (!isClosed) add(const SessionCheckRequested());
    });
  }

  /// Asks [server] whether it accepts the token.
  Future<SessionState> _check(Server server) async {
    try {
      await apiRepo.loadAuthToken();
      // Without a limit, a server that never answers would prevent any retry.
      final device = await apiRepo.client.getSelfAuthorizedDevice().timeout(
        checkTimeout,
      );
      return device.enabled
          ? SessionState.authenticated(server, device)
          : SessionState.unauthorized(server);
    } on DioException catch (error) {
      return switch (error.response?.statusCode) {
        401 || 403 => SessionState.unauthorized(server),
        _ => SessionState.failed(server, error),
      };
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      return SessionState.failed(server, error);
    }
  }
}
