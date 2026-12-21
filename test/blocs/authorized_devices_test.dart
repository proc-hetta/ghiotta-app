import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/authorized_devices.dart';
import 'package:ghiotta_app/models/models.dart';

import '../helpers.dart';

class _FakeAdapter implements HttpClientAdapter {
  late Future<ResponseBody> Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body) => ResponseBody.fromString(
  body,
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

String _device(String name) =>
    '{"id":1,"name":"$name","admin":true,"enabled":true}';

void main() {
  test('a load that began before a change does not undo it', () async {
    final slow = Completer<ResponseBody>();
    var loads = 0;
    final adapter = _FakeAdapter()
      ..respond = (options) => switch (options.method) {
        'PATCH' => Future.value(_json(_device('After'))),
        _ when ++loads == 1 => slow.future,
        _ => Future.value(_json('[${_device('After')}]')),
      };
    final repo = fakeApiRepo(adapter);
    addTearDown(repo.dispose);
    final bloc = AuthorizedDevicesBloc(apiRepo: repo);
    addTearDown(bloc.close);
    await pumpEventQueue();

    bloc.add(
      const AuthorizedDevicesEvent.changeRequested(
        1,
        PatchAuthorizedDevice(name: 'After'),
      ),
    );
    await pumpEventQueue();
    slow.complete(_json('[${_device('Before')}]'));
    await pumpEventQueue();
    expect(bloc.state.devices!.single.name, 'After');
    expect(bloc.state.isLoading, isFalse);
    expect(loads, 2);
  });
}
