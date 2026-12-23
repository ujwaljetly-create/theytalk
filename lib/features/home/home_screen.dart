import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/hero_art.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import '../agents/agents_screen.dart';
import '../groups/groups_screen.dart';
import '../scenes/create_scene_screen.dart';
import '../scenes/library_screen.dart';
import '../discussions/discussion_list.dart';
import '../social/friends_screen.dart';
import '../social/inbox_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  void _select(int index) {
    if (index == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateSceneScreen()));
      return;
    }
    setState(() => _tab = index);
  }
  void _friends() { Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsScreen())); }
  void _profile() { Navigator.push(context, MaterialPageRoute(builder: (_) => const _ProfileScreen())); }
  @override
  Widget build(BuildContext context) {
    final name = FirebaseAuth.instance.currentUser?.displayName ?? 'Creator';
    final Widget page = switch (_tab) {
      1 => const AgentsScreen(),
      3 => const GroupsScreen(),
      4 => const LibraryScreen(),
      _ => _Dashboard(name: name, onCreate: () => _select(2), onAgents: () => _select(1),
        onGroups: () => _select(3), onLibrary: () => _select(4), onFriends: _friends, onProfile: _profile),
    };
    return Scaffold(
      body: SafeArea(bottom: false, child: page),
      bottomNavigationBar: _StudioNav(selected: _tab, onSelected: _select),
    );
  }
}

class _StudioNav extends StatelessWidget {
  const _StudioNav({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    const names = ['Home', 'Agents', 'Create', 'Groups', 'Library'];
    const icons = [Icons.home_rounded, Icons.smart_toy_outlined, Icons.add, Icons.groups_outlined, Icons.video_library_outlined];
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF101620),
        border: Border(top: BorderSide(color: TheyTalkTheme.line))),
      child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(5, 7, 5, 5),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(5, (i) => Expanded(child: InkWell(
            onTap: () => onSelected(i), borderRadius: BorderRadius.circular(13),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                if (i == 2)
                  Container(width: 46, height: 46, decoration: const BoxDecoration(
                    shape: BoxShape.circle, gradient: TheyTalkTheme.gradient,
                    boxShadow: [BoxShadow(color: Color(0x668C49EB), blurRadius: 13)]),
                    child: const Icon(Icons.add, size: 30, color: Colors.white))
                else
                  Container(width: 46, height: 38, decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: selected == i ? const Color(0xFF28213D) : Colors.transparent),
                    child: Icon(icons[i], color: selected == i ? TheyTalkTheme.cyan : Colors.white70, size: 24)),
                const SizedBox(height: 3),
                Text(names[i], maxLines: 1, style: TextStyle(fontSize: 11,
                  fontWeight: selected == i ? FontWeight.w800 : FontWeight.w500,
                  color: selected == i ? TheyTalkTheme.purple : Colors.white70)),
              ],
            )),
          ))),
        ),
      )),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.name, required this.onCreate, required this.onAgents,
    required this.onGroups, required this.onLibrary, required this.onFriends, required this.onProfile});
  final String name;
  final VoidCallback onCreate, onAgents, onGroups, onLibrary, onFriends, onProfile;

  @override
  Widget build(BuildContext context) => StudioWidth(child: ListView(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
    children: [
      Row(children: [
        const TheyTalkLogo(size: 47),
        const SizedBox(width: 9),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: 'They', style: TextStyle(color: Colors.white)),
            TextSpan(text: 'Talk', style: TextStyle(color: TheyTalkTheme.purple)),
          ]), style: TextStyle(fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: -.7)),
          Text('AI agents · Friends · Conversations', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: TheyTalkTheme.muted, fontSize: 10.5)),
        ])),
        const InboxButton(),
        Semantics(button: true, label: 'Open profile', child: InkWell(onTap: onProfile,
          customBorder: const CircleBorder(), child: InitialAvatar(name: name, size: 37))),
      ]),
      const SizedBox(height: 17),
      Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: TheyTalkTheme.edge,
          boxShadow: const [BoxShadow(color: Color(0x447A3FD0), blurRadius: 15)]),
        padding: const EdgeInsets.all(1.4),
        child: ClipRRect(borderRadius: BorderRadius.circular(16.5), child: Stack(children: [
          Positioned.fill(child: Image.memory(theyTalkHero, fit: BoxFit.cover, alignment: Alignment.center)),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xEB080B12), Color(0x90101623), Color(0x22080B12)])))),
          ConstrainedBox(constraints: const BoxConstraints(minHeight: 196), child:
            Padding(padding: const EdgeInsets.fromLTRB(20, 20, 16, 22), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text('Simulate. Debate.\nExplore.', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900,
                  height: 1.08, color: Colors.white)),
                const SizedBox(height: 10),
                const Text('Create AI characters, set a scene\nand invite friends to watch.', style: TextStyle(
                  color: Colors.white, fontSize: 14.5, height: 1.4)),
                const SizedBox(height: 13),
                Row(children: [
                  const Icon(Icons.forum_outlined, color: TheyTalkTheme.cyan, size: 18),
                  const SizedBox(width: 7),
                  Flexible(child: Text('Welcome, ' + name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TheyTalkTheme.cyan, fontWeight: FontWeight.w700, fontSize: 12))),
                ]),
              ],
            )),
          ),
        ])),
      ),
      const SizedBox(height: 13),
      NeonButton(label: 'Create discussion', icon: Icons.add, onPressed: onCreate),
      const SizedBox(height: 13),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _QuickAction(icon: Icons.smart_toy_outlined, color: TheyTalkTheme.cyan,
          title: 'My agents', subtitle: 'Manage characters', onTap: onAgents)),
        const SizedBox(width: 10),
        Expanded(child: _QuickAction(icon: Icons.group_add_outlined, color: TheyTalkTheme.cyan,
          title: 'Invite friends', subtitle: 'Connect with friends', onTap: onFriends)),
      ]),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _QuickAction(icon: Icons.layers_outlined, color: TheyTalkTheme.purple,
          title: 'Groups & scenes', subtitle: 'Manage your groups', onTap: onGroups)),
        const SizedBox(width: 10),
        Expanded(child: _QuickAction(icon: Icons.video_library_outlined, color: TheyTalkTheme.purple,
          title: 'Library', subtitle: 'Revisit saved scenes', onTap: onLibrary)),
      ]),
      SectionTitle('Live now', icon: Icons.sensors, action: 'See all', onAction: onLibrary),
      const DiscussionList(activeOnly: true, limit: 3),
      SectionTitle('Recent scenes', icon: Icons.history, action: 'See all', onAction: onLibrary),
      DraftList(limit: 3, onCreate: onCreate),
      SectionTitle('Completed discussions', icon: Icons.play_circle_outline, action: 'See all', onAction: onLibrary),
      const DiscussionList(activeOnly: false, limit: 3),
    ],
  ));
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.color, required this.title,
    required this.subtitle, required this.onTap});
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => NeonPanel(onTap: onTap, padding: const EdgeInsets.all(12),
    child: Column(children: [
      Icon(icon, color: color, size: 35, shadows: [Shadow(color: color.withValues(alpha: .35), blurRadius: 12)]),
      const SizedBox(height: 9),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: TheyTalkTheme.muted)),
    ]),
  );
}

class _ProfileScreen extends StatefulWidget {
  const _ProfileScreen();
  @override
  State<_ProfileScreen> createState() => _ProfileScreenState();
}
class _ProfileScreenState extends State<_ProfileScreen> {
  bool _busy = false;
  Future<void> _signOut() async {
    if (_busy) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    try {
      await FirebaseAuth.instance.signOut();
      if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to sign out.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _verify(bool resend) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (resend) { await user?.sendEmailVerification(); }
      else { await user?.reload(); }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(resend
        ? 'Verification email sent.' : (FirebaseAuth.instance.currentUser?.emailVerified == true
          ? 'Email verified.' : 'Email not verified yet.'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to complete verification. Try again later.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName ?? 'TheyTalk member';
    return Scaffold(appBar: AppBar(title: const Text('Profile')),
      body: StudioWidth(child: ListView(padding: const EdgeInsets.all(16), children: [
        NeonPanel(accent: true, child: Column(children: [
          InitialAvatar(name: name, size: 80), const SizedBox(height: 12),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 24)),
          Text(user?.email ?? '', style: const TextStyle(color: TheyTalkTheme.muted)),
        ])),
        const SizedBox(height: 16),
        if (user != null && !user.emailVerified) ...[
          NeonPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Verify your email', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6), const Text('Check your inbox for the verification link.'),
            Wrap(spacing: 10, children: [
              TextButton(onPressed: _busy ? null : () => _verify(true), child: const Text('Resend')),
              TextButton(onPressed: _busy ? null : () => _verify(false), child: const Text('Refresh status')),
            ]),
          ])),
          const SizedBox(height: 12),
        ],
        NeonPanel(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsScreen())),
          child: const Row(children: [Icon(Icons.group_outlined, color: TheyTalkTheme.cyan), SizedBox(width: 10),
            Expanded(child: Text('Friends & friend code')), Icon(Icons.chevron_right)])),
        const SizedBox(height: 12),
        NeonPanel(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
          child: const Row(children: [Icon(Icons.notifications_outlined, color: TheyTalkTheme.purple), SizedBox(width: 10),
            Expanded(child: Text('Notifications')), Icon(Icons.chevron_right)])),
        const SizedBox(height: 20),
        OutlinedButton.icon(onPressed: _busy ? null : _signOut,
          icon: const Icon(Icons.logout), label: const Text('Sign out')),
      ])),
    );
  }
}
