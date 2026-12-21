import 'package:json_annotation/json_annotation.dart';

/// Decodes a JSON list of enum values with [enumMap] (a generated
/// `_$XEnumMap`), dropping the values this app doesn't know, so a server that
/// adds one keeps working.
List<T> knownEnumValues<T extends Enum, V>(
  Map<T, V> enumMap,
  List<dynamic> json,
) => [
  for (final value in json)
    ?$enumDecodeNullable(
      enumMap,
      value,
      unknownValue: JsonKey.nullForUndefinedEnumValue,
    ),
];
