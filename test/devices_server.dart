import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

Map<String, dynamic> device(
  String id,
  String kind, {
  String? name,
  List<String> actions = const [],
  Map<String, dynamic> fields = const {},
}) => {
  'id': id,
  'name': name,
  'kind': kind,
  'online': true,
  ...fields,
  'actions': actions,
};

const onOff = ['on', 'off', 'toggle'];

/// The parts of ghiotta-server about smart devices.
class FakeDevicesServer implements HttpClientAdapter {
  List<Map<String, dynamic>> devices;
  List<Map<String, dynamic>> presets = [];

  /// Devices that fail when a preset is applied.
  Set<String> failing = {};

  /// Holds the answer when a preset is applied.
  Completer<void>? applying;
  final streams = <StreamController<Uint8List>>[];

  /// "method path body" of the requests, but for the event stream.
  final requests = <String>[];

  /// Answers before the usual ones: a status, or an error to throw.
  Object? Function(RequestOptions options)? intercept;

  /// Whether devices report being switched.
  bool reports = true;

  /// Whether the name of a new device is taken.
  bool nameConflict = false;
  int _seq = 0;

  FakeDevicesServer(this.devices);

  ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
    body == null ? '' : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  void send(String event, Map<String, dynamic> data) => sendRaw(
    'event: $event\ndata: ${jsonEncode({'seq': _seq++, ...data})}\n\n',
  );

  void sendRaw(String text) => streams.last.add(utf8.encode(text));

  void change(String id, Map<String, dynamic> fields) {
    final device = devices.singleWhere((d) => d['id'] == id)..addAll(fields);
    if (!streams.last.isClosed) send('device', {'device': device});
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    if (path != '/devices/events') {
      requests.add('${options.method} $path ${jsonEncode(options.data)}');
    }
    switch (intercept?.call(options)) {
      case final int status:
        return _json(status, {'status': status, 'title': 'Error'});
      case final error?:
        throw error;
    }
    if (path == '/devices/events') {
      streams.add(StreamController());
      send('snapshot', {
        'connected': true,
        'devices': devices,
        'presets': presets,
      });
      return ResponseBody(streams.last.stream, 200);
    }
    if (path == '/matter/commission') {
      final data = options.data as Map<String, dynamic>;
      final added = device(
        '9:1',
        'light',
        name: nameConflict ? null : data['name'] as String?,
        actions: [...onOff, 'set_fade'],
        fields: {'on': false, 'fade_seconds': 0.0},
      );
      devices.add(added);
      send('device', {'device': added});
      return _json(201, {
        'node_id': 9,
        'devices': [added],
        'name_conflict': nameConflict,
      });
    }
    if (path.endsWith('/apply')) await applying?.future;
    if (path.startsWith('/presets')) return _presets(options, path);
    if (path.startsWith('/matter/nodes/')) {
      final node = path.split('/').last;
      final removed = devices.where((d) => '${d['id']}'.startsWith('$node:'));
      for (final {'id': id} in removed.toList()) {
        devices.removeWhere((d) => d['id'] == id);
        send('removed', {'id': id});
      }
      return _json(204, null);
    }
    final id = options.uri.pathSegments[3];
    if (path.endsWith('/name')) {
      change(id, options.data as Map<String, dynamic>);
      return _json(200, devices.singleWhere((d) => d['id'] == id));
    }
    final action = (options.data as Map<String, dynamic>)['action'];
    if (reports && (action == 'on' || action == 'off')) {
      scheduleMicrotask(() => change(id, {'on': action == 'on'}));
    }
    return _json(202, null);
  }

  static Iterable<String> _idsOf(Map<String, dynamic> preset) =>
      (preset['devices'] as List).map(
        (entry) => (entry as Map)['id'] as String,
      );

  Map<String, dynamic> _saved(Object? id) => {
    'id': id,
    'state': {'on': devices.singleWhere((d) => d['id'] == id)['on']},
  };

  ResponseBody _presets(RequestOptions options, String path) {
    final data = options.data as Map<String, dynamic>?;
    final saved = (data?['devices'] as List?)?.map(_saved).toList();
    if (options.method == 'POST' && path == '/presets') {
      final preset = {'id': 9, 'name': data!['name'], 'devices': saved};
      presets.add(preset);
      send('preset', {'preset': preset});
      return _json(201, preset);
    }
    final id = int.parse(options.uri.pathSegments[3]);
    final preset = presets.singleWhere((p) => p['id'] == id);
    switch (options.method) {
      case 'PATCH':
        preset.addAll({'name': ?data!['name'], 'devices': ?saved});
        send('preset', {'preset': preset});
        return _json(200, preset);
      case 'DELETE':
        presets.remove(preset);
        send('preset_removed', {'id': id});
        return _json(204, null);
    }
    return _json(200, {
      'results': [
        for (final device in _idsOf(preset))
          {
            'id': device,
            'error': failing.contains(device)
                ? {'kind': 'timeout', 'message': 'No answer'}
                : null,
          },
      ],
    });
  }

  @override
  void close({bool force = false}) {}
}
