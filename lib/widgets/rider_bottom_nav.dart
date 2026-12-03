import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bottom nav shared by every rider screen: Home, Track, Messages, Activity.
/// Messaging lives ONLY here - never duplicated in the app bar.
class RiderBottomNav extends StatefulWidget {
  final int currentIndex;
  final bool showTrack;
  final bool showMessages;
  const RiderBottomNav({
    super.key,
    required this.currentIndex,
    this.showTrack = true,
    this.showMessages = true,
  });

  @override
  State<RiderBottomNav> createState() => _RiderBottomNavState();
}

class _RiderBottomNavState extends State<RiderBottomNav> {
  void _onTap(BuildContext context, int index) {
    if (index == widget.currentIndex) return;
    context.goNamed(_tabs[index].routeName);
  }

  List<_BottomNavTab> get _tabs => [
    const _BottomNavTab(
      routeName: 'home',
      icon: Icon(Icons.home_outlined),
      activeIcon: Icon(Icons.home),
      label: 'Home',
    ),
    if (widget.showTrack)
      const _BottomNavTab(
        routeName: 'track',
        icon: Icon(Icons.directions_bus_outlined),
        activeIcon: Icon(Icons.directions_bus),
        label: 'Track',
      ),
    if (widget.showMessages)
      const _BottomNavTab(
        routeName: 'messages',
        icon: Icon(Icons.chat_bubble_outline),
        activeIcon: Icon(Icons.chat_bubble),
        label: 'Messages',
      ),
    const _BottomNavTab(
      routeName: 'activity',
      icon: Icon(Icons.history),
      label: 'Activity',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    return BottomNavigationBar(
      // currentIndex is the index within the currently visible tabs.
      currentIndex: widget.currentIndex,
      onTap: (i) => _onTap(context, i),
      items: tabs
          .map(
            (tab) => BottomNavigationBarItem(
              icon: tab.icon,
              activeIcon: tab.activeIcon,
              label: tab.label,
            ),
          )
          .toList(growable: false),
    );
  }
}

class _BottomNavTab {
  final String routeName;
  final Widget icon;
  final Widget activeIcon;
  final String label;

  const _BottomNavTab({
    required this.routeName,
    required this.icon,
    Widget? activeIcon,
    required this.label,
  }) : activeIcon = activeIcon ?? icon;
}
