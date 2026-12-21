import 'package:auto_route/auto_route.dart';
import 'package:ghiotta_app/router.gr.dart';

@AutoRouterConfig(replaceInRouteName: 'Page,Route')
class AppRouter extends RootStackRouter {
  @override
  RouteType get defaultRouteType => const RouteType.material();

  @override
  List<AutoRoute> get routes => [
    AutoRoute(
      initial: true,
      page: RootWrapperRoute.page,
      children: [
        AutoRoute(page: ConnectingRoute.page),
        AutoRoute(page: NetworkDeniedRoute.page),
        AutoRoute(page: UnauthorizedRoute.page),
        AutoRoute(
          initial: true,
          page: MainStackRoute.page,
          children: [
            AutoRoute(
              initial: true,
              page: DashboardWrapperRoute.page,
              children: [
                AutoRoute(initial: true, page: PresetsRoute.page),
                AutoRoute(page: SmartDevicesRoute.page),
                AutoRoute(page: AuthorizedDevicesRoute.page),
              ],
            ),
            AutoRoute(page: AddAuthorizedDeviceRoute.page),
            AutoRoute(page: AddSmartDeviceRoute.page),
            AutoRoute(page: EditPresetRoute.page),
          ],
        ),
      ],
    ),
  ];
}
