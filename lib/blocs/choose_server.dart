import 'package:ghiotta_app/repos/server_store.dart';

/// Which of the [announced] servers to use, if any. One that works is never
/// left for another, except to go back to the [remembered] one.
Server? chooseServer(
  List<Server> announced, {
  required Server? remembered,
  required Server? current,
  required bool hasFailed,
}) {
  Server? withId(String? id) =>
      announced.where((server) => server.id == id).firstOrNull;

  if (withId(remembered?.id) case final server?) return server;
  if (current == null) return announced.firstOrNull;
  if (hasFailed) {
    if (_nextAfter(current, announced) case final server?) return server;
  }
  // Its address may have changed.
  return withId(current.id);
}

/// The one announced after [current], starting over at the end, so that each
/// has its turn. Null if there are no others.
Server? _nextAfter(Server current, List<Server> announced) {
  final position = announced.indexWhere((server) => server.id == current.id);
  return [
    ...announced.skip(position + 1),
    ...announced,
  ].where((server) => server.id != current.id).firstOrNull;
}
