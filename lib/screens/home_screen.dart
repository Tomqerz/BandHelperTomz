import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme.dart';
import 'library_screen.dart';
import 'settings_screen.dart';
import 'setlists_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.scope});
  final AppScope scope;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      SetlistsScreen(scope: widget.scope),
      LibraryScreen(scope: widget.scope),
      SettingsScreen(scope: widget.scope),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 600;
    if (!wide) {
      return Scaffold(
        body: SafeArea(child: pages[_tab]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.queue_music), label: 'Setlist'),
            NavigationDestination(icon: Icon(Icons.library_music), label: 'Lagu'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Pengaturan'),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Icon(Icons.graphic_eq, size: 36, color: kAccent),
              ),
              destinations: const [
                NavigationRailDestination(icon: Icon(Icons.queue_music), label: Text('Setlist')),
                NavigationRailDestination(icon: Icon(Icons.library_music), label: Text('Lagu')),
                NavigationRailDestination(icon: Icon(Icons.settings), label: Text('Pengaturan')),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages[_tab]),
          ],
        ),
      ),
    );
  }
}
