import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class DashboardWrapperPage extends StatelessWidget {
  const DashboardWrapperPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionBloc, SessionState>(
      // Keeps the tabs while this page is leaving the screen at the end of the
      // session.
      buildWhen: (_, state) => state is SessionAuthenticated,
      builder: (context, state) {
        final isAdmin = state.isAdmin;
        // The key starts over from the first tab when the tabs change.
        return _DashboardTabs(key: ValueKey(isAdmin), isAdmin: isAdmin);
      },
    );
  }
}

class _DashboardTabs extends StatelessWidget {
  final bool isAdmin;

  const _DashboardTabs({super.key, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    final t = context.t.dashboard;
    return AutoTabsRouter(
      routes: [
        const PresetsRoute(),
        const SmartDevicesRoute(),
        if (isAdmin) const AuthorizedDevicesRoute(),
      ],
      builder: (context, child) {
        final tabsRouter = AutoTabsRouter.of(context);
        return Scaffold(
          // Its messages show inside the tabs, where they don't cover the FABs.
          body: ScaffoldMessenger(child: child),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tabsRouter.activeIndex,
            onDestinationSelected: tabsRouter.setActiveIndex,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.palette_outlined),
                selectedIcon: const Icon(Icons.palette),
                label: t.presets,
              ),
              NavigationDestination(
                icon: const Icon(Icons.lightbulb_outline),
                selectedIcon: const Icon(Icons.lightbulb),
                label: t.smartDevices,
              ),
              if (isAdmin)
                NavigationDestination(
                  icon: const Icon(Icons.phonelink_lock_outlined),
                  selectedIcon: const Icon(Icons.phonelink_lock),
                  label: t.authorizedDevices,
                ),
            ],
          ),
        );
      },
    );
  }
}
