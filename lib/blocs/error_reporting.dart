import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';

mixin ErrorReporting<State> on BlocBase<State> {
  /// Logs [error], unless ApiRepo already did.
  void report(Object error, StackTrace stackTrace) {
    if (error is! DioException) addError(error, stackTrace);
  }
}
