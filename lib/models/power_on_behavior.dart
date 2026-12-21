import 'package:json_annotation/json_annotation.dart';

/// What a device does when power comes back.
@JsonEnum(fieldRename: FieldRename.snake)
enum PowerOnBehavior { off, on, toggle, previous }
