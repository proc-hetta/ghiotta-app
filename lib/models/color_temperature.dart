import 'package:freezed_annotation/freezed_annotation.dart';

part 'color_temperature.freezed.dart';
part 'color_temperature.g.dart';

/// A light's color temperature and its range, in kelvin.
@freezed
abstract class ColorTemperature with _$ColorTemperature {
  const factory ColorTemperature({
    required int kelvin,
    required int minKelvin,
    required int maxKelvin,
  }) = _ColorTemperature;

  factory ColorTemperature.fromJson(Map<String, dynamic> json) =>
      _$ColorTemperatureFromJson(json);
}
