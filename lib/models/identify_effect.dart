import 'package:json_annotation/json_annotation.dart';

/// Effect played by the `trigger_effect` action.
@JsonEnum(fieldRename: FieldRename.snake)
enum IdentifyEffect { blink, breathe, okay, channelChange, finish, stop }
