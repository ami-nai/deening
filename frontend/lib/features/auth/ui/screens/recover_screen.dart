import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/error/failures.dart';
import '../providers/auth_provider.dart';

class RecoverScreen extends ConsumerStatefulWidget {
  const RecoverScreen({super.key});

  @override
  ConsumerState<RecoverScreen> createState() => _RecoverScreenState();
}

class _RecoverScreenState extends ConsumerState<RecoverScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy || (!resend && !_form.currentState!.validate())) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      final email = _email.text.trim().toLowerCase();
      if (!_codeSent || resend) {
        final result = await repository.recover(email: email);
        result.fold((failure) => throw failure, (_) {});
        if (mounted) setState(() => _codeSent = true);
      } else {
        final result = await repository.reset(
          email: email,
          code: _code.text.trim(),
          newPassword: _password.text,
        );
        result.fold((failure) => throw failure, (_) {});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Password reset. Sign in with your new password.')),
          );
          context.go('/login');
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is Failure
            ? error.message
            : 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recover password')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_codeSent
                  ? 'If an account uses this email, a recovery code has been sent. Enter it below.'
                  : 'Enter your recovery email to reset your password.'),
              const SizedBox(height: 24),
              TextFormField(
                controller: _email,
                readOnly: _codeSent || _busy,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Enter a valid email',
              ),
              if (_codeSent) ...[
                TextFormField(
                  controller: _code,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Recovery code'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your recovery code'
                      : null,
                ),
                TextFormField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                  validator: (value) => (value?.length ?? 0) < 8
                      ? 'Password must be at least 8 characters'
                      : null,
                ),
                TextFormField(
                  enabled: !_busy,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Confirm password'),
                  validator: (value) =>
                      value != _password.text ? 'Passwords do not match' : null,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : () => _submit(),
                child: Text(_busy
                    ? 'Please wait…'
                    : _codeSent
                        ? 'Reset password'
                        : 'Send recovery code'),
              ),
              if (_codeSent) ...[
                TextButton(
                    onPressed: _busy ? null : () => _submit(resend: true),
                    child: const Text('Resend code')),
                TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _codeSent = false;
                              _error = null;
                              _code.clear();
                              _password.clear();
                            }),
                    child: const Text('Use a different email')),
              ],
              TextButton(
                  onPressed: _busy ? null : () => context.go('/login'),
                  child: const Text('Back to sign in')),
            ],
          ),
        ),
      ),
    );
  }
}
