import 'package:json_annotation/json_annotation.dart';

/// Fan speed mode.
@JsonEnum(fieldRename: FieldRename.snake)
enum FanMode { off, low, medium, high, on, auto, smart }
