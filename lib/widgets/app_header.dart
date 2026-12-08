import 'package:material_ui/material_ui.dart';

import '../main.dart';
import 'profile_switcher.dart';

class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    this.showProfileSwitcher = false,
    this.showBack = false,
  });

  final bool showProfileSwitcher;

  /// Shows a back arrow for screens opened as a pushed route.
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 44,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      leadingWidth: 52,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: 8),
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, size: 20),
              ),
            )
          : Padding(
              padding: const EdgeInsets.only(left: 20, top: 6, bottom: 6),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF2459A9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.favorite, color: Colors.white, size: 18),
              ),
            ),
      title: const Text(
        'MedTime Plus',
        style: TextStyle(
          color: Color(0xFF17233C),
          fontWeight: FontWeight.w900,
          fontSize: 13,
        ),
      ),
      actions: [
        if (showProfileSwitcher) const ProfileSwitcherButton(),
        if (!showBack)
          IconButton(
            tooltip: 'Menu',
            onPressed: () => AppNavigationScope.of(context)?.openMenu(),
            icon: const Icon(Icons.menu_rounded, size: 19),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF2F5F9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
        const SizedBox(width: 12),
      ],
    );
  }
}
