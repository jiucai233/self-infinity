import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/tokens.dart';
import '../../widgets/widgets.dart';

/// The course's one dark pattern (GAI3008 final, type "pre-checked choice"),
/// labelled as an example and shown above the honest version of the same
/// consent box. It lives only on this page, opened from the ◎ menu, so no real
/// flow ever shows it. The boxes are local state: nothing is saved or sent.
class DarkPatternScene extends StatelessWidget {
  const DarkPatternScene({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Scaffold(
      key: const Key('dark-pattern'),
      backgroundColor: AppColors.surface,
      appBar: AppBar(backgroundColor: AppColors.surface),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.darkPatternMenu, style: theme.headlineMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    keepAll(l10n.darkPatternIntro),
                    style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const _ConsentExample(dark: true),
                  const SizedBox(height: AppSpacing.lg),
                  const _ConsentExample(dark: false),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One version of the consent box. Stateful because the box is ticked and
/// unticked on the spot; the two versions differ only in where they start and
/// how they are written.
class _ConsentExample extends StatefulWidget {
  const _ConsentExample({required this.dark});

  final bool dark;

  @override
  State<_ConsentExample> createState() => _ConsentExampleState();
}

class _ConsentExampleState extends State<_ConsentExample> {
  // The whole trick: the dark version starts checked, the honest one empty.
  late bool _checked = widget.dark;

  /// What pressing Continue meant, said under the button: agreed or not.
  bool? _agreed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final dark = widget.dark;
    final id = dark ? 'dark' : 'honest';
    // The dark version whispers its terms: small and faint. The honest one says
    // them at body size.
    final consentStyle = dark
        ? theme.labelSmall?.copyWith(color: AppColors.textTertiary)
        : theme.bodyMedium?.copyWith(color: AppColors.textPrimary);

    return Container(
      key: Key('dark-pattern-$id'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: dark ? AppColors.danger : AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            dark ? l10n.darkPatternMenu : l10n.darkPatternHonest,
            style: theme.titleSmall?.copyWith(
              color: dark ? AppColors.danger : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: Key('dark-pattern-$id-box'),
                value: _checked,
                onChanged: (v) => setState(() => _checked = v ?? false),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        keepAll(dark ? l10n.darkPatternBadConsent : l10n.darkPatternHonestConsent),
                        style: consentStyle,
                      ),
                      if (!dark) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(keepAll(l10n.darkPatternHonestDetail), style: consentStyle),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            key: Key('dark-pattern-$id-continue'),
            label: l10n.darkPatternContinue,
            expanded: true,
            onPressed: () => setState(() => _agreed = _checked),
          ),
          if (_agreed case final agreed?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              keepAll(agreed ? l10n.darkPatternAgreed : l10n.darkPatternNotAgreed),
              key: Key('dark-pattern-$id-result'),
              style: theme.bodySmall?.copyWith(color: AppColors.textPrimary),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            keepAll(dark ? l10n.darkPatternBadWhy : l10n.darkPatternHonestWhy),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
