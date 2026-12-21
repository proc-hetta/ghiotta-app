import 'package:json_annotation/json_annotation.dart';

/// State of the connection to matterjs-server.
@JsonEnum(fieldRename: FieldRename.snake)
enum MatterConnectionState {
  connecting,
  connected,
  disconnected,
  incompatible,

  /// A value added to the server after this app was built.
  unknown,
}
