import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:theytalk/core/theme.dart';
import 'package:theytalk/features/auth/auth_screen.dart';
import 'package:theytalk/features/home/home_screen.dart';

class TheyTalkApp extends StatelessWidget {
  const TheyTalkApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TheyTalk',
    debugShowCheckedModeBanner: false,
    theme: TheyTalkTheme.dark,
    home: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.data == null ? const AuthScreen() : const HomeScreen();
      },
    ),
  );
}
