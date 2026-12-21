import 'package:dio/dio.dart';
import 'package:ghiotta_app/repos/api_client.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:ghiotta_app/repos/token_store.dart';
import 'package:rxdart/rxdart.dart';
import 'package:talker/talker.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

/// Talks to one [server] at a time, with the token for that server.
class ApiRepo {
  final Talker talker;
  final Dio dio;
  final ApiClient client;
  final TokenStore tokenStore;

  Server? _server;
  Server? get server => _server;

  String? _authToken;

  /// Null until [loadAuthToken].
  String? get authToken => _authToken;

  final PublishSubject<int> _rejectionStreamController = PublishSubject();

  /// Emits the status whenever the server rejects the token (401), or its use
  /// on an admin route (403). The token is kept: a new one is rejected too,
  /// until an admin authorizes it. Leaves out
  /// [ApiClient.getSelfAuthorizedDevice], which asks precisely that.
  Stream<int> get rejectionStream => _rejectionStreamController.stream;

  ApiRepo({
    required this.talker,
    required this.dio,
    required this.tokenStore,
    Server? server,
  }) : client = ApiClient(dio) {
    if (server != null) setServer(server);
    dio.interceptors.addAll([
      InterceptorsWrapper(onRequest: _authorize, onError: _reportRejection),
      TalkerDioLogger(
        talker: talker,
        settings: const TalkerDioLoggerSettings(
          printRequestHeaders: true,
          // Bodies may hold secrets: device tokens, Wi-Fi passwords, setup
          // codes.
          printRequestData: false,
          printResponseHeaders: true,
          printResponseMessage: true,
          hiddenHeaders: {'Authorization'},
        ),
      ),
    ]);
  }

  Future<void> dispose() => _rejectionStreamController.close();

  /// Makes requests go to [server], without a token until [loadAuthToken].
  void setServer(Server server) {
    final current = _server;
    if (current == null ||
        TokenStore.keyOf(server) != TokenStore.keyOf(current)) {
      _authToken = null;
    }
    _server = server;
    dio.options.baseUrl = server.url.toString();
  }

  /// Makes requests carry the token for [server].
  Future<void> loadAuthToken() async {
    final server = _server!;
    final token = await tokenStore.load(server);
    // Another server may have been set meanwhile.
    if (TokenStore.keyOf(server) == TokenStore.keyOf(_server!)) {
      _authToken = token;
    }
  }

  void _authorize(RequestOptions options, RequestInterceptorHandler handler) {
    if (authToken case final token? when _isForServer(options.uri)) {
      options.headers.putIfAbsent('Authorization', () => 'Bearer $token');
    }
    handler.next(options);
  }

  void _reportRejection(DioException error, ErrorInterceptorHandler handler) {
    final status = error.response?.statusCode;
    if ((status == 401 || status == 403) &&
        error.requestOptions.path != selfPath &&
        !_rejectionStreamController.isClosed) {
      _rejectionStreamController.add(status!);
    }
    handler.next(error);
  }

  bool _isForServer(Uri uri) => switch (server?.url) {
    final url? =>
      uri.scheme == url.scheme && uri.host == url.host && uri.port == url.port,
    null => false,
  };
}
