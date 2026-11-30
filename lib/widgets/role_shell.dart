import 'package:material_ui/material_ui.dart';

import '../data/app_store.dart';
import '../services/station_settings_service.dart';
import 'app_top_bar.dart';
import 'bottom_nav_bar.dart';

/// Page frame with a bottom navigation bar. Each role has its own shell.
/// A child screen can switch tabs with: RoleShell.of(context)?.goTo(2)
class RoleShell extends StatefulWidget {
  const RoleShell({
    super.key,
    required this.pages,
    required this.items,
    required this.onBellTap,
    this.ownerMode = false,
  });

  final List<Widget> pages;
  final List<NavItem> items;
  final VoidCallback onBellTap;
  final bool ownerMode;

  /// Works from tabs (found in the widget tree) and from pushed screens
  /// such as the order confirmation (found through the active shell).
  static RoleShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<RoleShellState>() ??
      RoleShellState._active;

  @override
  State<RoleShell> createState() => RoleShellState();
}

class RoleShellState extends State<RoleShell> {
  static RoleShellState? _active;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _active = this;
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    super.dispose();
  }

  void goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final profileIndex = widget.items.indexWhere(
      (item) => item.label == 'Profile',
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_index != profileIndex)
              ListenableBuilder(
                listenable: Listenable.merge([
                  AppStore.instance,
                  StationSettingsService.instance,
                ]),
                builder: (context, _) {
                  final profileName =
                      AppStore.instance.currentUserProfile?.displayName
                          .trim() ??
                      '';
                  final stationName = StationSettingsService
                      .instance
                      .settings
                      .name
                      .trim();
                  final title = widget.ownerMode && stationName.isNotEmpty
                      ? stationName
                      : profileName;

                  return AppTopBar(
                    title: title.isEmpty ? 'there' : title,
                    onBellTap: widget.onBellTap,
                  );
                },
              ),
            Expanded(
              child: IndexedStack(index: _index, children: widget.pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        index: _index,
        onChanged: goTo,
        items: widget.items,
      ),
    );
  }
}
