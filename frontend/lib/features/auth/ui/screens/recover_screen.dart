import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/error/failures.dart';
import '../../../../shared/widgets/custom_text_field.dart';
import '../../../../shared/widgets/loading_overlay.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_icons.dart';
import '../widgets/auth_shell.dart';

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
  final _confirmPassword = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy || (!resend && !_form.currentState!.validate())) return;
    FocusScope.of(context).unfocus();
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
    final actionLabel = _codeSent ? 'Reset password' : 'Send recovery code';

    return LoadingOverlay(
      isLoading: _busy,
      child: AuthShell(
        title: _codeSent ? 'Reset password' : 'Recover password',
        body: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _codeSent
                    ? 'If an account uses this email, a recovery code has been sent. Enter it below.'
                    : 'Enter your recovery email to reset your password.',
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.45,
                  color: Color(0xFF8D949E),
                ),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Email',
                hintText: 'Enter email',
                controller: _email,
                readOnly: _codeSent || _busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: _codeSent ? TextInputAction.next : TextInputAction.done,
                prefixIcon: AuthIcons.icon(AuthIcons.email, height: 16),
                validator: (value) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(value?.trim() ?? '')
                        ? null
                        : 'Enter a valid email',
              ),
              if (_codeSent) ...[
                const SizedBox(height: 14),
                CustomTextField(
                  label: 'Recovery code',
                  hintText: 'Enter recovery code',
                  controller: _code,
                  textInputAction: TextInputAction.next,
                  prefixIcon: AuthIcons.icon(AuthIcons.password, height: 12),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your recovery code'
                      : null,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  label: 'New password',
                  hintText: 'New password',
                  controller: _password,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  prefixIcon: AuthIcons.icon(AuthIcons.password, height: 12),
                  validator: (value) => (value?.length ?? 0) < 8
                      ? 'Password must be at least 8 characters'
                      : null,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  label: 'Confirm password',
                  hintText: 'Confirm',
                  controller: _confirmPassword,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  prefixIcon: AuthIcons.icon(AuthIcons.password, height: 12),
                  validator: (value) =>
                      value != _password.text ? 'Passwords do not match' : null,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFD92D20),
                  ),
                ),
              ],
            ],
          ),
        ),
        action: AuthCircleButton(
          onPressed: () => _submit(),
          isLoading: _busy,
          semanticLabel: actionLabel,
        ),
        footer: Column(
          children: [
            if (_codeSent) ...[
              AuthFooterLink(
                prompt: "Didn't get the code? ",
                action: 'Resend',
                onTap: () => _submit(resend: true),
              ),
              const SizedBox(height: 10),
              AuthFooterLink(
                prompt: 'Wrong email? ',
                action: 'Use a different one',
                onTap: () => setState(() {
                  _codeSent = false;
                  _error = null;
                  _code.clear();
                  _password.clear();
                  _confirmPassword.clear();
                }),
              ),
              const SizedBox(height: 10),
            ],
            AuthFooterLink(
              prompt: 'Remembered it? ',
              action: 'Back to sign in',
              onTap: () => context.go('/login'),
            ),
          ],
        ),
      ),
    );
  }
}
