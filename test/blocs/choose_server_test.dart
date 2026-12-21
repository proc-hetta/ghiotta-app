import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/choose_server.dart';
import 'package:ghiotta_app/repos/server_store.dart';

void main() {
  Server at(String id, [int host = 1]) =>
      (id: id, url: Uri.parse('http://10.0.0.$host'));
  final [a, b, c] = [at('a'), at('b'), at('c')];

  test('takes the first one when there is none', () {
    Server? choose(List<Server> announced) => chooseServer(
      announced,
      remembered: null,
      current: null,
      hasFailed: false,
    );
    expect(choose([a, b]), a);
    expect(choose([]), isNull);
  });

  test('prefers the remembered one, at its new address', () {
    for (final (current, hasFailed) in [(null, false), (a, false), (a, true)]) {
      final chosen = chooseServer(
        [a, at('b', 2)],
        remembered: b,
        current: current,
        hasFailed: hasFailed,
      );
      expect(chosen, at('b', 2));
    }
  });

  test('keeps one that works', () {
    Server? choose(List<Server> announced) =>
        chooseServer(announced, remembered: null, current: b, hasFailed: false);
    expect(choose([a, b]), b);
    expect(choose([a, at('b', 2)]), at('b', 2));
    // Nothing new: it may still be reachable.
    expect(choose([a]), isNull);
  });

  test('gives each its turn after a failure', () {
    Server? choose(List<Server> announced, Server current) => chooseServer(
      announced,
      remembered: null,
      current: current,
      hasFailed: true,
    );
    expect(choose([a, b, c], a), b);
    expect(choose([a, b, c], b), c);
    expect(choose([a, b, c], c), a);
    expect(choose([b, c], a), b);
    // The only one, maybe at a new address.
    expect(choose([at('a', 2)], a), at('a', 2));
  });
}
