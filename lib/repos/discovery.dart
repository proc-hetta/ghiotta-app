import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/repos/app_visibility.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:rxdart/rxdart.dart';
import 'package:talker/talker.dart';

part 'discovery.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class DiscoveredServer with _$DiscoveredServer {
  const factory DiscoveredServer({
    required String id,
    required String name,
    String? version,
    required Uri url,
  }) = _DiscoveredServer;
}

/// Looks for servers on the local network while the app is on screen.
class DiscoveryRepo {
  static const String serviceType = '_ghiotta._tcp';

  final Talker talker;
  final BonsoirDiscovery Function() createDiscovery;

  /// How long to wait before starting again after an error.
  final Duration restartDelay;

  late final StreamSubscription<bool> _wantedSubscription;
  bool _isWanted = false;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _eventSubscription;
  Timer? _restartTimer;

  /// Starts and stops one after the other.
  Future<void> _lastUpdate = Future.value();

  final BehaviorSubject<List<DiscoveredServer>> _serversStreamController =
      BehaviorSubject.seeded(const []);
  ValueStream<List<DiscoveredServer>> get serversStream =>
      _serversStreamController.stream;
  List<DiscoveredServer> get servers => serversStream.value;

  final Map<String, DiscoveredServer> _servers = {};

  DiscoveryRepo({
    required this.talker,
    required LocalNetworkRepo localNetworkRepo,
    required AppVisibility appVisibility,
    this.createDiscovery = _createDiscovery,
    this.restartDelay = const Duration(seconds: 5),
  }) {
    _wantedSubscription =
        Rx.combineLatest2(
          appVisibility.stream,
          // Started without access, it would never find anything.
          localNetworkRepo.accessStream,
          (isVisible, access) => isVisible && access == true,
        ).distinct().listen((isWanted) {
          _isWanted = isWanted;
          _update();
        });
  }

  static BonsoirDiscovery _createDiscovery() =>
      BonsoirDiscovery(type: serviceType);

  Future<void> dispose() async {
    await _wantedSubscription.cancel();
    _isWanted = false;
    await _update();
    await _serversStreamController.close();
  }

  Future<void> _update() => _lastUpdate = _lastUpdate.then((_) async {
    if (!_isWanted) {
      await _stop();
    } else if (_discovery == null) {
      await _start();
    }
  });

  Future<void> _start() async {
    // One that was stopped can't be started again.
    final discovery = _discovery = createDiscovery();
    // What was published stays until something else is found.
    _servers.clear();
    try {
      await discovery.initialize();
      _eventSubscription = discovery.eventStream?.listen(
        _onEvent,
        onError: (Object error, StackTrace stackTrace) {
          // Without details it is about a single service.
          if (error case PlatformException(:final message, details: null)) {
            talker.warning('mDNS: $message');
          } else {
            _restartLater(discovery, error, stackTrace);
          }
        },
      );
      await discovery.start();
      talker.info('mDNS discovery of $serviceType started');
    } catch (error, stackTrace) {
      _restartLater(discovery, error, stackTrace);
    }
  }

  Future<void> _stop() async {
    _restartTimer?.cancel();
    final discovery = _discovery;
    _discovery = null;
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    if (discovery == null || !discovery.isReady) return;
    try {
      await discovery.stop();
    } catch (error, stackTrace) {
      talker.handle(error, stackTrace, "Can't stop mDNS discovery");
    }
  }

  void _restartLater(
    BonsoirDiscovery failed,
    Object error,
    StackTrace stackTrace,
  ) {
    talker.handle(error, stackTrace, 'mDNS discovery failed');
    if (failed != _discovery) return;
    _restartTimer?.cancel();
    _restartTimer = Timer(restartDelay, () {
      _lastUpdate = _lastUpdate.then((_) => _stop());
      _update();
    });
  }

  void _onEvent(BonsoirDiscoveryEvent event) {
    switch (event) {
      case BonsoirDiscoveryServiceFoundEvent(:final service):
        talker.debug('mDNS found ${service.name}, resolving');
        service
            .resolve(_discovery!.serviceResolver)
            .catchError(
              (Object error, StackTrace stackTrace) => talker.handle(
                error,
                stackTrace,
                "mDNS couldn't resolve ${service.name}",
              ),
            );
      case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
          BonsoirDiscoveryServiceUpdatedEvent(:final service):
        final server = _toServer(service);
        if (server == null) {
          _servers.remove(service.name);
        } else {
          talker.info(
            'mDNS resolved ${server.name} (${server.id}) at ${server.url}',
          );
          _servers[service.name] = server;
        }
        _publish();
      case BonsoirDiscoveryServiceLostEvent(:final service):
        talker.info('mDNS lost ${service.name}');
        _servers.remove(service.name);
        _publish();
      case BonsoirDiscoveryServiceResolveFailedEvent():
        talker.warning("mDNS couldn't resolve a $serviceType service");
      default:
        break;
    }
  }

  void _publish() {
    if (!_serversStreamController.isClosed) {
      _serversStreamController.add(List.unmodifiable(_servers.values));
    }
  }

  DiscoveredServer? _toServer(BonsoirService service) {
    final attributes = service.attributes;
    final id = attributes['id'];
    if (id == null || id.isEmpty) {
      talker.warning('mDNS service ${service.name} has no id, skipped');
      return null;
    }

    // TXT `host` (e.g. the domain of a TLS certificate) wins over the resolved
    // addresses; IPv4 is preferred since IPv6 ones may be link-local.
    final addresses = service.hostAddresses;
    final host =
        attributes['host'] ??
        addresses.where((address) => !address.contains(':')).firstOrNull ??
        addresses.firstOrNull;
    if (host == null) {
      talker.warning('mDNS service ${service.name} has no address, skipped');
      return null;
    }
    final scheme = attributes['scheme'] ?? 'http';
    if (scheme != 'http' && scheme != 'https') {
      talker.warning("mDNS service ${service.name} isn't HTTP, skipped");
      return null;
    }
    return DiscoveredServer(
      id: id,
      name: service.name,
      version: attributes['version'],
      url: Uri(scheme: scheme, host: host, port: service.port),
    );
  }
}
