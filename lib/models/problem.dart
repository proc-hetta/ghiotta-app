import 'package:freezed_annotation/freezed_annotation.dart';

part 'problem.freezed.dart';
part 'problem.g.dart';

/// An error response (`application/problem+json`).
@freezed
abstract class Problem with _$Problem {
  const factory Problem({
    required int status,
    required String title,

    /// Set on 4xx responses.
    String? detail,
  }) = _Problem;

  factory Problem.fromJson(Map<String, dynamic> json) =>
      _$ProblemFromJson(json);
}
