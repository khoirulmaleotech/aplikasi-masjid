import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/tokens.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    (Icons.volunteer_activism_outlined, Icons.volunteer_activism, 'Infaq'),
    (Icons.storefront_outlined, Icons.storefront, 'Toko'),
    (Icons.menu_book_outlined, Icons.menu_book, 'Kajian'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Akun'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: Semantics(
                    button: true, selected: shell.currentIndex == i, label: _tabs[i].$3,
                    child: InkWell(
                      onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(shell.currentIndex == i ? _tabs[i].$2 : _tabs[i].$1, color: shell.currentIndex == i ? c.brand : c.inkMuted, size: 26),
                        const SizedBox(height: 2),
                        Text(_tabs[i].$3, style: TextStyle(fontSize: 12, fontWeight: shell.currentIndex == i ? FontWeight.w700 : FontWeight.w500, color: shell.currentIndex == i ? c.brand : c.inkMuted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
