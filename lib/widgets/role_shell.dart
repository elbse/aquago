import 'package:flutter/material.dart';

import 'bottom_nav_bar.dart';

/// Page frame with a bottom navigation bar. Each role has its own shell.
/// A child screen can switch tabs with: RoleShell.of(context)?.goTo(2)
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.pages, required this.items});

  final List<Widget> pages;
  final List<NavItem> items;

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
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: widget.pages),
      ),
      bottomNavigationBar: AppBottomNav(
        index: _index,
        onChanged: goTo,
        items: widget.items,
      ),
    );
  }
}
