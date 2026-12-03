import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/auth_service.dart';
import '../../l10n/l10n.dart';
import '../../theme/tokens.dart';

/// Back from a password-reset link (`AuthService.recovering`): the account is
/// signed in, and a new password is set before the app opens.
///
/// [fromSettings]: opened from the account menu, for an account that has none
/// yet (one made with Google) or wants another; it closes once saved.
class SetPasswordScene extends StatefulWidget {
  const SetPasswordScene({super.key, this.fromSettings = false});

  final bool fromSettings;

  @override
  State<SetPasswordScene> createState() => _SetPasswordSceneState();
}

class _SetPasswordSceneState extends State<SetPasswordScene> {
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  // After the first failed save the field re-checks as it is edited.
  bool _submitted = false;
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final auth = context.read<AuthService>();
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _submitted = true;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await auth.updatePassword(_password.text);
    if (!mounted) return;
    if (result.isOk && widget.fromSettings) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(context.l10n.passwordSaved)));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = result.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final auth = context.watch<AuthService>();
    final fromSettings = widget.fromSettings;
    return Scaffold(
      key: const Key('set-password'),
      backgroundColor: AppColors.surface,
      appBar: fromSettings ? AppBar(backgroundColor: AppColors.surface) : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fromSettings ? context.l10n.setPasswordTitle : context.l10n.setNewPassword,
                    style: theme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    fromSettings ? context.l10n.setPasswordBlurb : context.l10n.setNewPasswordBlurb,
                    style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                  if (auth.email case final email?) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(email, style: theme.bodySmall?.copyWith(color: AppColors.textTertiary)),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  Form(
                    key: _formKey,
                    child: TextFormField(
                      key: const Key('new-password'),
                      controller: _password,
                      obscureText: !_show,
                      autofocus: true,
                      autofillHints: const [AutofillHints.newPassword],
                      enabled: !_busy,
                      validator: (v) => AuthService.validatePassword(v, newPassword: true),
                      autovalidateMode: _submitted
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      onFieldSubmitted: (_) => _save(),
                      decoration: InputDecoration(
                        hintText: context.l10n.passwordWithMin(AuthService.minPasswordLength),
                        suffixIcon: IconButton(
                          tooltip: _show ? context.l10n.hidePassword : context.l10n.showPassword,
                          icon: Icon(
                            _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 18,
                          ),
                          onPressed: () => setState(() => _show = !_show),
                        ),
                      ),
                    ),
                  ),
                  if (_error case final e?) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      e,
                      key: const Key('set-password-error'),
                      style: theme.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton(
                    key: const Key('save-password'),
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: Text(context.l10n.saveNewPassword),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
