import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:theytalk/core/theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false, _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose(); _password.dispose(); _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        final result = await auth.createUserWithEmailAndPassword(
          email: _email.text.trim(), password: _password.text,
        );
        final user = result.user!;
        await user.updateDisplayName(_name.text.trim());
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'displayName': _name.text.trim(),
          'email': user.email,
          'emailLower': user.email?.toLowerCase(),
          'createdAt': FieldValue.serverTimestamp(),
        });
        await user.sendEmailVerification();
      } else {
        await auth.signInWithEmailAndPassword(
          email: _email.text.trim(), password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? e.code);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to finish sign-up. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email to reset your password.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('If this email is registered, check your inbox.')),
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Form(key: _form, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Icon(Icons.forum_rounded, size: 72, color: TheyTalkTheme.purple),
            const SizedBox(height: 20),
            const Text('TheyTalk', textAlign: TextAlign.center,
              style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
            const Text('Create. Connect. Converse.', textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60)),
            const SizedBox(height: 48),
            Text(_register ? 'Create your account' : 'Welcome back',
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            if (_register) ...[
              TextFormField(controller: _name,
                decoration: const InputDecoration(labelText: 'Display name'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null),
              const SizedBox(height: 12),
            ],
            TextFormField(controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email'),
            const SizedBox(height: 12),
            TextFormField(controller: _password, obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
              validator: (v) => (v ?? '').length >= 6 ? null : 'Use at least 6 characters'),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 14),
              child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : _submit,
              child: Padding(padding: const EdgeInsets.all(12),
                child: Text(_busy ? 'Please wait…' : (_register ? 'Create account' : 'Sign in')))),
            if (!_register) TextButton(onPressed: _resetPassword,
              child: const Text('Forgot password?')),
            TextButton(onPressed: _busy ? null : () => setState(() {
              _register = !_register; _error = null;
            }), child: Text(_register
              ? 'Already have an account? Sign in'
              : 'New to TheyTalk? Create an account')),
          ],
        )),
      ),
    ))),
  );
}
