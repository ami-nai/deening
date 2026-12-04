import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../shared/widgets/custom_text_field.dart';
import '../../../../shared/widgets/loading_overlay.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_icons.dart';
import '../widgets/auth_shell.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  late TextEditingController _usernameController;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _register() async {
    if (ref.read(authNotifierProvider).isLoading ||
        !_formKey.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();

    await ref.read(authNotifierProvider.notifier).register(
          username: _usernameController.text.trim(),
          password: _passwordController.text,
          email: email.isEmpty ? null : email.toLowerCase(),
        );

    if (mounted) {
      final authState = ref.read(authNotifierProvider);
      authState.whenData((auth) {
        if (auth != null) {
          context.go('/home');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState is AsyncLoading;

    return LoadingOverlay(
      isLoading: isLoading,
      child: AuthShell(
        title: 'Create Account',
        body: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomTextField(
                label: 'Username',
                hintText: 'Enter username',
                controller: _usernameController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final username = value?.trim() ?? '';
                  if (username.isEmpty) return 'Username is required';
                  if (username.length < 3 || username.length > 30) {
                    return 'Username must be between 3 and 30 characters';
                  }
                  if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
                    return 'Use only letters, numbers, and underscores';
                  }
                  return null;
                },
                prefixIcon: AuthIcons.icon(AuthIcons.person),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                label: 'Email',
                hintText: 'Enter email (Optional)',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isEmpty ||
                          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                      ? null
                      : 'Please enter a valid email';
                },
                prefixIcon: AuthIcons.icon(AuthIcons.email, height: 16),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                label: 'Password',
                hintText: 'Enter password',
                controller: _passwordController,
                isPassword: true,
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.length ?? 0) < 8
                    ? 'Password must be at least 8 characters'
                    : null,
                prefixIcon: AuthIcons.icon(AuthIcons.password, height: 12),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                label: 'Confirm Password',
                hintText: 'Confirm password',
                controller: _confirmPasswordController,
                isPassword: true,
                textInputAction: TextInputAction.done,
                validator: (value) => value != _passwordController.text
                    ? 'Passwords do not match'
                    : null,
                prefixIcon: AuthIcons.icon(AuthIcons.password, height: 12),
              ),
              if (authState.hasError) ...[
                const SizedBox(height: 12),
                Semantics(
                    liveRegion: true,
                    child: Text(
                      authState.error.toString(),
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    )),
              ],
            ],
          ),
        ),
        action: AuthCircleButton(
          onPressed: _register,
          isLoading: isLoading,
          semanticLabel: 'Create Account',
        ),
        footer: AuthFooterLink(
          prompt: 'Already have an account? ',
          action: 'Login',
          onTap: () => context.go('/login'),
        ),
      ),
    );
  }
}
