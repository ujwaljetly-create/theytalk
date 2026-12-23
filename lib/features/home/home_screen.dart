import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:theytalk/core/theme.dart';
import 'package:theytalk/features/agents/agents_screen.dart';
import 'package:theytalk/features/groups/groups_screen.dart';
import '../social/friends_screen.dart';
import '../social/inbox_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final pages = [
      _Dashboard(name: user?.displayName ?? 'Creator'),
      const AgentsScreen(),
      const GroupsScreen(),
      const FriendsScreen(),
      _Profile(user: user),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: TheyTalkTheme.surface,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.smart_toy_outlined), selectedIcon: Icon(Icons.smart_toy), label: 'Agents'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Groups'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Friends'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [
    const Row(children: [Expanded(child: Text('TheyTalk', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900))), InboxButton()]),
    const SizedBox(height: 30),
    Text('Welcome, $name', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    const Text('Build your cast of AI personalities and bring them together.',
      style: TextStyle(color: Colors.white60, fontSize: 16)),
    const SizedBox(height: 28),
    Card(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.auto_awesome, color: TheyTalkTheme.cyan, size: 38),
        const SizedBox(height: 14),
        const Text('Your conversation studio', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Create agents, then form a group and invite friends to watch. Live AI discussions and summaries are coming next.'),
      ]))),
  ]);
}

class _Profile extends StatelessWidget {
  const _Profile({required this.user});
  final User? user;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [
    const Text('Profile', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
    const SizedBox(height: 30),
    const CircleAvatar(radius: 35, child: Icon(Icons.person, size: 34)),
    const SizedBox(height: 16),
    Text(user?.displayName ?? 'TheyTalk member', textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    Text(user?.email ?? '', textAlign: TextAlign.center),
    const SizedBox(height: 24),
    if (user != null && !user!.emailVerified)
      Card(child: ListTile(title: const Text('Verify your email'),
        subtitle: const Text('Check your inbox for the verification email.'),
        trailing: TextButton(onPressed: () async {
          await user!.sendEmailVerification();
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Verification email sent.')));
        }, child: const Text('Resend')))),
    const SizedBox(height: 20),
    OutlinedButton.icon(onPressed: () => FirebaseAuth.instance.signOut(),
      icon: const Icon(Icons.logout), label: const Text('Sign out')),
  ]);
}
