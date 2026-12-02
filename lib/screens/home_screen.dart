import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth_state.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/ui.dart';
import 'customer_requests_screen.dart';
import 'rider_work_screen.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Logged-in shell: slim top bar + bottom tab bar (tabs depend on the role).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  List<_Tab> _tabsFor(AppUser user) {
    if (user.role == 'customer') {
      return const [
        _Tab('Home', Icons.home_outlined, Icons.home),
        _Tab('New', Icons.add_circle_outline, Icons.add_circle),
        _Tab('Requests', Icons.list_alt_outlined, Icons.list_alt),
        _Tab('Profile', Icons.person_outline, Icons.person),
      ];
    }
    if (user.isRider) {
      return const [
        _Tab('Home', Icons.home_outlined, Icons.home),
        _Tab('Available', Icons.inbox_outlined, Icons.inbox),
        _Tab('My jobs', Icons.work_outline, Icons.work),
        _Tab('Profile', Icons.person_outline, Icons.person),
      ];
    }
    return const [
      _Tab('Home', Icons.home_outlined, Icons.home),
      _Tab('Profile', Icons.person_outline, Icons.person),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user;
    if (user == null) return const SizedBox.shrink();

    final tabs = _tabsFor(user);
    final index = _index.clamp(0, tabs.length - 1);
    final current = tabs[index];
    final c = context.colors;

    Widget page;
    if (current.label == 'Home') {
      page = _DashboardTab(user: user, onGo: (i) => setState(() => _index = i));
    } else if (current.label == 'Profile') {
      page = _ProfileTab(user: user);
    } else if (user.role == 'customer' && current.label == 'New') {
      page = CustomerNewRequestScreen(
        onCreated: () => setState(() => _index = 2),
      );
    } else if (user.role == 'customer' && current.label == 'Requests') {
      page = CustomerRequestsScreen(
        onNewRequest: () => setState(() => _index = 1),
      );
    } else if (user.isRider && current.label == 'Available') {
      page = RiderAvailableScreen(
        onJobAccepted: () => setState(() => _index = 2),
      );
    } else if (user.isRider && current.label == 'My jobs') {
      page = const RiderJobsScreen();
    } else {
      page = EmptyState(
        icon: current.icon,
        title: current.label,
        message: 'This section is not available for this account.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(size: 32),
            const SizedBox(width: 10),
            const Text('PaUtos',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            RolePill(user.role),
          ],
        ),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout, size: 20),
            onPressed: () => context.read<AuthState>().logout(),
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: c.line),
        ),
      ),
      body: GlowBackground(child: SafeArea(top: false, child: page)),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.selectedIcon),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({required this.user, required this.onGo});
  final AppUser user;
  final void Function(int index) onGo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = user.fullName.trim().isEmpty ? '' : user.fullName.trim().split(' ').first;
    final rider = user.rider;
    final verification = rider?['verification'] as String?;
    final waiting = user.isRider && rider != null && verification != 'approved';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            InitialsAvatar(user.fullName, size: 60),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    first.isEmpty ? 'Hi there' : 'Hi, $first',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.isRider ? 'Rider dashboard' : 'What do you need done today?',
                    style: TextStyle(color: c.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (user.isRider && verification != null) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(
              'Verification: ${verification[0].toUpperCase()}${verification.substring(1)}',
              tone: verification == 'approved'
                  ? BadgeTone.ok
                  : verification == 'rejected'
                      ? BadgeTone.bad
                      : BadgeTone.warn,
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (waiting) ...[
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: c.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Your rider account is waiting for admin approval. '
                    'You can accept requests once it is approved.',
                    style: TextStyle(color: c.text2, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (user.role == 'customer') ...[
          ActionTile(
            featured: true,
            icon: Icons.add,
            title: 'New request',
            subtitle: 'Water, groceries, bills or any errand.',
            onTap: () => onGo(1),
          ),
          const SizedBox(height: 14),
          ActionTile(
            icon: Icons.list_alt_outlined,
            title: 'My requests',
            subtitle: 'Track active errands and see your history.',
            onTap: () => onGo(2),
          ),
        ] else if (user.isRider) ...[
          ActionTile(
            featured: true,
            icon: Icons.inbox_outlined,
            title: 'Available requests',
            subtitle: 'Errands you can accept right now.',
            onTap: () => onGo(1),
          ),
          const SizedBox(height: 14),
          ActionTile(
            icon: Icons.work_outline,
            title: 'My jobs & earnings',
            subtitle: 'Your current job and completed deliveries.',
            onTap: () => onGo(2),
          ),
        ] else
          AppCard(
            child: Text(
              'Admin tools are available on the web dashboard.',
              style: TextStyle(color: c.text2),
            ),
          ),
      ],
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AppCard(
          child: Row(
            children: [
              InitialsAvatar(user.fullName),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(user.email, style: TextStyle(color: c.muted)),
                    const SizedBox(height: 8),
                    RolePill(user.role),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Switch between dark and light.', style: TextStyle(color: c.muted)),
            secondary: Icon(dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                color: c.orangeText),
            value: dark,
            onChanged: (_) => context.read<ThemeController>().toggle(Theme.of(context).brightness),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => context.read<AuthState>().logout(),
          icon: Icon(Icons.logout, color: c.red, size: 20),
          label: Text('Log out', style: TextStyle(color: c.red)),
          style: OutlinedButton.styleFrom(side: BorderSide(color: c.red.withValues(alpha: 0.45))),
        ),
      ],
    );
  }
}
