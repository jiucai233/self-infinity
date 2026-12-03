import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/api_exception.dart';
import '../../api/life_tree.dart';
import '../../api/models.dart';
import '../../app/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/widgets.dart';
import '../stage/profile_controller.dart';
import '../stage/stage_controller.dart';
import 'delete_course.dart';
import 'stat_strip.dart';
import '../../l10n/l10n.dart';

/// The card that opens when you tap a point of the life tree: a stack of
/// paper (two sheets peek out behind it) with what that point means for you.
///
/// * **Skill** (and a course's root): status, best score, attempts, lessons,
///   the audit history (newest first, a score bar each), lesson cards, and
///   `Take it on` / `Open node`.
/// * **Course**: the same, plus its progress and which main quest it serves.
/// * **Main quest**: progress over its courses, the courses, `Attach a course`.
/// * **You**: your identity, win condition and stakes.
class NodeSheet extends StatelessWidget {
  const NodeSheet({
    super.key,
    required this.node,
    required this.tree,
    required this.onClose,
    required this.onOpenSkill,
    required this.onOutline,
    this.scrollController,
  });

  final LifeNode node;
  final LifeTree tree;
  final VoidCallback onClose;
  final ValueChanged<int> onOpenSkill;

  /// Show this course in the outline view.
  final ValueChanged<int> onOutline;

  /// Set: the card is the body of a bottom sheet (a phone) and scrolls with
  /// this controller, so that a drag anywhere on it moves the sheet.
  final ScrollController? scrollController;

  static const double width = 360;

  @override
  Widget build(BuildContext context) {
    final body = switch (node.kind) {
      LifeKind.self => _SelfBody(tree: tree),
      LifeKind.course || LifeKind.skill => _SkillBody(
        key: ValueKey('skill-body-${node.key}'),
        node: node,
        tree: tree,
        onOpenSkill: onOpenSkill,
        onOutline: onOutline,
      ),
    };
    final header = Row(
      children: [
        Expanded(child: _Kicker(node: node)),
        IconButton(
          key: const Key('node-sheet-close'),
          tooltip: context.l10n.close,
          visualDensity: Theme.of(context).visualDensity,
          icon: const Icon(Icons.close_rounded, size: 18),
          onPressed: onClose,
        ),
      ],
    );
    final controller = scrollController;
    if (controller != null) {
      return Material(
        key: Key('node-sheet-${node.key}'),
        color: AppColors.surface,
        elevation: 8,
        shadowColor: AppColors.primary.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: AppColors.glow.withValues(alpha: 0.7)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.md,
            AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  key: const Key('node-sheet-handle'),
                  margin: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outlineStrong,
                    borderRadius: AppRadius.pillBorder,
                  ),
                ),
              ),
              header,
              // The sheet's right edge is nearer for the close button's sake; the
              // rest keeps the same room on both sides.
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.xs,
                  right: AppSpacing.xl - AppSpacing.md,
                ),
                child: body,
              ),
            ],
          ),
        ),
      );
    }
    return _PaperStack(
      key: Key('node-sheet-${node.key}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two sheets peek out below the card, like a stack of paper.
class _PaperStack extends StatelessWidget {
  const _PaperStack({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    BoxDecoration sheet(Color color, List<BoxShadow> shadow) => BoxDecoration(
      color: color,
      borderRadius: AppRadius.cardBorder,
      border: Border.all(color: AppColors.outline),
      boxShadow: shadow,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          top: 16,
          bottom: -12,
          left: 14,
          right: 14,
          child: DecoratedBox(decoration: sheet(AppColors.surfaceHigh, AppShadows.paper)),
        ),
        Positioned.fill(
          top: 8,
          bottom: -6,
          left: 7,
          right: 7,
          child: DecoratedBox(decoration: sheet(AppColors.sidebar, AppShadows.paper)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.cardBorder,
            border: Border.all(color: AppColors.glow.withValues(alpha: 0.7)),
            boxShadow: AppShadows.float,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// `Main quest`, `Course · Boss`, `Node`, `You` over the title.
class _Kicker extends StatelessWidget {
  const _Kicker({required this.node});

  final LifeNode node;

  @override
  Widget build(BuildContext context) {
    final text = switch (node.kind) {
      LifeKind.self => context.l10n.you,
      LifeKind.course => node.goalId == null ? context.l10n.sideQuestCourse : context.l10n.course,
      LifeKind.skill => node.boss ? context.l10n.boss : context.l10n.node,
    };
    return Text(
      text.toUpperCase(),
      key: const Key('node-sheet-kicker'),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.textTertiary,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: AppSpacing.md),
    child: Text(
      text,
      key: const Key('node-sheet-title'),
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.textTertiary),
    ),
  );
}

/// Big numbers in a row.
class _Numbers extends StatelessWidget {
  const _Numbers(this.items);

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Row(
        children: [
          for (final (label, value) in items)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.labelSmall?.copyWith(color: AppColors.textTertiary)),
                  Text(value, style: theme.headlineLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Widget _statusChip(AppLocalizations l, LifeNode n) {
  if (n.status == null) return const SizedBox.shrink();
  if (n.isMastered) return StatusChip.success(l.dotCleared, key: const Key('node-sheet-status'));
  if (n.failed) return StatusChip.neutral(l.auditFailed, key: const Key('node-sheet-status'));
  if (n.isAvailable) return StatusChip.primary(l.dotReady, key: const Key('node-sheet-status'));
  return StatusChip.neutral(l.dotLocked, key: const Key('node-sheet-status'));
}

// ---------------------------------------------------------------------------

class _SkillBody extends StatefulWidget {
  const _SkillBody({
    super.key,
    required this.node,
    required this.tree,
    required this.onOpenSkill,
    required this.onOutline,
  });

  final LifeNode node;
  final LifeTree tree;
  final ValueChanged<int> onOpenSkill;
  final ValueChanged<int> onOutline;

  @override
  State<_SkillBody> createState() => _SkillBodyState();
}

class _SkillBodyState extends State<_SkillBody> {
  /// The skill's overview: asked once for each node, again only on `Try again`.
  /// [FutureBuilder] drops the answer of a future it no longer holds, so a
  /// slow first answer cannot overwrite a retry's (nor a disposed sheet).
  late Future<SkillOverview>? _overview = _load();

  Future<SkillOverview>? _load() {
    final id = widget.node.skillId;
    return id == null ? null : context.read<SelfInfinityApi>().getSkillOverview(id);
  }

  @override
  void didUpdateWidget(_SkillBody old) {
    super.didUpdateWidget(old);
    // Another node must not show this one's overview (the sheet is also keyed
    // by node, so this is a second line of defence).
    if (old.node.skillId != widget.node.skillId) _overview = _load();
  }

  /// A second tap before the page is drawn again is the same tap.
  bool _retried = false;

  void _retry() {
    if (_retried) return;
    _retried = true;
    setState(() {
      _overview = _load();
    });
  }

  /// The course's name (its root's title), unless this is the course itself.
  String? get _courseName {
    final n = widget.node;
    if (n.kind == LifeKind.course) return null;
    return widget.tree.nodes
        .where((c) => c.kind == LifeKind.course && c.courseId == n.courseId)
        .firstOrNull
        ?.label;
  }

  @override
  Widget build(BuildContext context) {
    _retried = false;
    final n = widget.node;
    final theme = Theme.of(context).textTheme;
    final lessons = context.select<StageController, List<Principle>>(
      (s) => [
        for (final p in s.lessons)
          if (p.skillId == n.skillId) p,
      ],
    );
    return FutureBuilder<SkillOverview>(
      future: _overview,
      builder: (context, snap) {
        // The snapshot keeps the last data/error while a new future runs, so
        // only a finished one counts: a retry shows loading, not the old error.
        final done = _overview != null && snap.connectionState == ConnectionState.done;
        final failed = done && snap.hasError;
        final overview = done && !failed ? snap.data : null;
        final loading = _overview != null && overview == null && !failed;
        final audits =
            overview?.audits.where((a) => a.status != AuditStatus.active).toList() ?? const [];
        final best = audits
            .map((a) => a.score)
            .whereType<int>()
            .fold<int?>(
              null,
              (m, s) => m == null || s > m ? s : m,
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Title(n.label),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _statusChip(context.l10n, n),
                if (overview?.skill.bestStars case final stars?)
                  StarRow(key: const Key('node-sheet-best-stars'), stars: stars, size: 16),
                if (n.unexpanded)
                  StatusChip.neutral(context.l10n.dotUnexpanded, key: const Key('node-sheet-unexpanded')),
                if (_courseName != null)
                  Text(
                    _courseName!,
                    style: theme.bodySmall?.copyWith(color: AppColors.textTertiary),
                  ),
              ],
            ),
            if (n.kind == LifeKind.course)
              _CourseProgress(node: n, tree: widget.tree, onOutline: widget.onOutline),
            if (n.skillId != null)
              // Best and attempts come from the overview: they are left out
              // until it is here, never shown as 0 or "—" while unknown.
              _Numbers([
                if (overview != null) ...[
                  (context.l10n.best, best == null ? '—' : '$best'),
                  (context.l10n.attempts, '${audits.length}'),
                ],
                (context.l10n.lessons, '${lessons.length}'),
              ]),
            if (n.skillId != null) ...[
              _SectionLabel(context.l10n.auditHistory),
              if (failed)
                _HistoryError(error: snap.error!, onRetry: _retry)
              else if (loading)
                LinearProgressIndicator(
                  key: const Key('node-sheet-loading'),
                  semanticsLabel: context.l10n.loading,
                  minHeight: 2,
                  color: AppColors.textTertiary,
                  backgroundColor: AppColors.surfaceHigh,
                )
              else if (audits.isEmpty)
                Text(
                  // Only finished audits are listed: one that is still open
                  // is said to be, not "none".
                  overview!.audits.isEmpty ? context.l10n.noAuditsYet : context.l10n.auditInProgress,
                  key: const Key('node-sheet-no-audits'),
                  style: theme.bodyMedium?.copyWith(color: AppColors.textTertiary),
                )
              else
                for (final a in audits.take(8)) _AuditRow(audit: a),
            ],
            if (lessons.isNotEmpty) ...[
              _SectionLabel(context.l10n.lessonCards),
              for (final p in lessons.take(3)) _LessonRow(lesson: p),
            ],
            if (n.skillId != null) ...[
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                key: const Key('node-sheet-open'),
                onPressed: () => widget.onOpenSkill(n.skillId!),
                child: Text(n.isLocked ? context.l10n.openNode : context.l10n.takeItOn),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The history could not be loaded: what went wrong, in a line, and a button
/// that asks once more (a compact [ErrorView]).
class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('node-sheet-error'),
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              ErrorView.messageFor(error),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.danger),
            ),
          ),
        ),
        TextButton.icon(
          key: const Key('node-sheet-retry'),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(context.l10n.tryAgain),
        ),
      ],
    );
  }
}

/// One finished audit: date, verdict, score, and a bar as long as the score.
class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.audit});

  final AuditSummary audit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final passed = audit.status == AuditStatus.passed;
    final score = audit.score;
    final color = passed ? AppColors.success : AppColors.danger;
    return Padding(
      key: Key('audit-row-${audit.id}'),
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  formatLocal(audit.createdAt, style: DateStyle.monthDay),
                  style: theme.bodySmall?.copyWith(color: AppColors.textTertiary),
                ),
              ),
              StarRow(stars: audit.stars, size: 16),
              const Spacer(),
              Text(score == null ? '—' : '$score', style: theme.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.bar),
            child: LinearProgressIndicator(
              value: (score ?? 0) / 100,
              minHeight: 3,
              color: color,
              backgroundColor: AppColors.surfaceHigh,
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.lesson});

  final Principle lesson;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lesson.title, style: theme.labelLarge),
          if (lesson.misconception != null && lesson.misconception!.isNotEmpty)
            Text(
              lesson.misconception!,
              style: theme.bodySmall?.copyWith(color: AppColors.danger),
            ),
        ],
      ),
    );
  }
}

/// A course: its progress, the main quest it serves (changeable), and a link
/// to its outline.
class _CourseProgress extends StatelessWidget {
  const _CourseProgress({required this.node, required this.tree, required this.onOutline});

  final LifeNode node;
  final LifeTree tree;
  final ValueChanged<int> onOutline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final skills = tree.skillsOf(node.courseId!);
    final done = skills.where((s) => s.isMastered).length;
    final goals = context.select<StageController, List<Goal>>((s) => s.goals);
    final current = goals.where((g) => g.id == node.goalId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Row(
        children: [
          ProgressRing(
            key: const Key('course-ring'),
            value: skills.isEmpty ? 0 : done / skills.length,
            label: '$done/${skills.length}',
            size: 56,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.serves,
                  style: theme.labelSmall?.copyWith(color: AppColors.textTertiary),
                ),
                PopupMenuButton<int>(
                  key: const Key('course-goal-menu'),
                  tooltip: context.l10n.chooseMainQuest,
                  onSelected: (goalId) => unawaited(_attach(context, goals, goalId)),
                  itemBuilder: (_) => [
                    for (final g in goals) PopupMenuItem(value: g.id, child: Text(g.title)),
                    PopupMenuItem(value: -1, child: Text(context.l10n.sideQuestNone)),
                  ],
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: targetSize(context)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            current?.title ?? context.l10n.sideQuest,
                            key: const Key('course-goal'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.labelLarge,
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('course-outline'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: () => onOutline(node.courseId!),
                  child: Text(context.l10n.seeOutline),
                ),
                TextButton(
                  key: const Key('course-delete'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    foregroundColor: AppColors.danger,
                  ),
                  onPressed: () => unawaited(
                    confirmDeleteCourse(
                      context,
                      courseId: node.courseId!,
                      courseName: node.label,
                      nodeCount: skills.length,
                    ),
                  ),
                  child: Text(context.l10n.deleteCourse),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Moves the course under [goalId] (-1: no main quest).
  Future<void> _attach(BuildContext context, List<Goal> goals, int goalId) async {
    final api = context.read<SelfInfinityApi>();
    final appState = context.read<AppState>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final courseId = node.courseId!;
    try {
      if (goalId == -1) {
        final owner = goals.where((g) => g.courseIds.contains(courseId)).firstOrNull;
        if (owner != null) {
          await api.updateGoal(
            owner.id,
            courseIds: [
              for (final c in owner.courseIds)
                if (c != courseId) c,
            ],
          );
        }
      } else {
        final goal = goals.firstWhere((g) => g.id == goalId);
        await api.updateGoal(
          goalId,
          courseIds: [...goal.courseIds.where((c) => c != courseId), courseId],
        );
      }
      appState.markDataChanged();
    } on ApiException catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(e.userMessage)));
    }
  }
}

// ---------------------------------------------------------------------------

class _SelfBody extends StatelessWidget {
  const _SelfBody({required this.tree});

  final LifeTree tree;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final profile = context.select<ProfileController, Profile>((p) => p.profile);
    final goals = context.select<StageController, List<Goal>>((s) => s.goals);
    Widget quote(String label, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.labelSmall?.copyWith(color: AppColors.textTertiary)),
          const SizedBox(height: 2),
          Text(text.isEmpty ? '—' : text, style: theme.bodyMedium),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Title(profile.identity.isEmpty ? context.l10n.you : profile.identity),
        _Numbers([
          (context.l10n.dotCleared, '${tree.stats.mastered}'),
          (context.l10n.mainQuests, '${goals.length}'),
          (context.l10n.lessons, '${tree.stats.lessons}'),
        ]),
        quote(context.l10n.winCondition, profile.vision),
        quote(context.l10n.stakes, profile.antiVision),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.l10n.editUnderCharacter,
          style: theme.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
      ],
    );
  }
}
