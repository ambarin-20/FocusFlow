import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../models/mistake_model.dart';
import '../../models/subject_model.dart';
import '../../providers/mistake_provider.dart';
import '../../providers/subject_provider.dart';
import 'widgets/ask_in_circle_sheet.dart';
import 'widgets/mistake_card.dart';
import 'widgets/mistake_editor_sheet.dart';

class MistakesScreen extends StatefulWidget {
  const MistakesScreen({super.key});

  @override
  State<MistakesScreen> createState() => _MistakesScreenState();
}

class _MistakesScreenState extends State<MistakesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(MistakeModel mistake) async {
    final provider = context.read<MistakeProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete mistake entry?'),
        content: Text('"${mistake.question}" will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await provider.deleteMistake(mistake.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      ok ? 'Mistake deleted' : 'Could not delete mistake',
      isError: !ok,
    );
  }

  SubjectModel? _findSubject(List<SubjectModel> subjects, String? id) {
    if (id == null || id.isEmpty) return null;
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MistakeProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;
    final items = provider.filteredMistakes;
    final topReason = provider.topReason;
    final weakestSub = _findSubject(subjects, provider.weakestSubjectId);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            // Header row
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mistake Log',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Turn past errors into exam-day strengths',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1D3E5E),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => MistakeEditorSheet.show(context),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text(
                    'Log Mistake',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Overview & Analytics Card
            GlowTiltCard(
              radius: 22,
              padding: const EdgeInsets.all(16),
              tiltIntensity: 0.10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StatPill(
                        label: 'Total Logged',
                        value: '${provider.totalCount}',
                        color: const Color(0xFF1D3E5E),
                        bgColor: const Color(0xFFE0ECFF),
                      ),
                      const SizedBox(width: 8),
                      _StatPill(
                        label: 'Needs Review',
                        value: '${provider.needsReviewCount}',
                        color: const Color(0xFFDC2626),
                        bgColor: const Color(0xFFFEE2E2),
                      ),
                      const SizedBox(width: 8),
                      _StatPill(
                        label: 'Mastered',
                        value: '${provider.masteredCount}',
                        color: const Color(0xFF15803D),
                        bgColor: const Color(0xFFDCFCE7),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mastery Progress',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF334155),
                        ),
                      ),
                      Text(
                        '${(provider.masteryProgress * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: provider.masteryProgress,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF16A34A),
                      ),
                    ),
                  ),
                  if (topReason != null || weakestSub != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (topReason != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: topReason.bgColor,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Top pattern: ${topReason.label}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: topReason.color,
                              ),
                            ),
                          ),
                        if (weakestSub != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  weakestSub.colorValue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Focus area: ${weakestSub.name}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: weakestSub.colorValue,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Self-Test / Revision Mode Toggle Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: provider.hideSolutions
                    ? const Color(0xFFEFF6FF)
                    : Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: provider.hideSolutions
                      ? const Color(0xFF93C5FD)
                      : Colors.white,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    provider.hideSolutions
                        ? Icons.visibility_off_rounded
                        : Icons.quiz_outlined,
                    size: 20,
                    color: const Color(0xFF2563EB),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Self-Test Mode (Hide Solutions)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Solve each problem first before revealing answers',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: provider.hideSolutions,
                    activeThumbColor: const Color(0xFF2563EB),
                    onChanged: (_) => provider.toggleHideSolutions(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Search box
            TextField(
              controller: _searchCtrl,
              onChanged: provider.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search questions, chapters, or solutions...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: provider.searchQuery.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          provider.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Status filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: provider.statusFilter == null,
                    onSelected: (_) => provider.setStatusFilter(null),
                  ),
                  const SizedBox(width: 6),
                  for (final st in MistakeStatus.values) ...[
                    ChoiceChip(
                      label: Text(st.label),
                      selected: provider.statusFilter == st,
                      selectedColor: st.bgColor,
                      onSelected: (_) => provider.setStatusFilter(
                        provider.statusFilter == st ? null : st,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Subject + Reason dropdown filters
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: subjects.any(
                                (s) => s.id == provider.selectedSubjectId)
                            ? provider.selectedSubjectId
                            : null,
                        isExpanded: true,
                        hint: const Text(
                          'All Subjects',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text(
                              'All Subjects',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          for (final s in subjects)
                            DropdownMenuItem<String?>(
                              value: s.id,
                              child: Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                        ],
                        onChanged: provider.setSubjectFilter,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<MistakeReason?>(
                        value: provider.reasonFilter,
                        isExpanded: true,
                        hint: const Text(
                          'All Reasons',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        items: [
                          const DropdownMenuItem<MistakeReason?>(
                            value: null,
                            child: Text(
                              'All Reasons',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          for (final r in MistakeReason.values)
                            DropdownMenuItem<MistakeReason?>(
                              value: r,
                              child: Text(
                                r.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                        ],
                        onChanged: provider.setReasonFilter,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Content body
            if (provider.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (provider.error != null)
              GlowTiltCard(
                radius: 20,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(provider.error!),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: provider.retry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (items.isEmpty)
              GlowTiltCard(
                radius: 22,
                padding: const EdgeInsets.all(26),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE0ECFF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.psychology_alt_rounded,
                        size: 32,
                        color: Color(0xFF1D3E5E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      provider.totalCount == 0
                          ? 'No mistakes logged yet'
                          : 'No mistakes match your filters',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      provider.totalCount == 0
                          ? 'Save tricky questions, calculation errors, and key takeaways so you never repeat them in exams.'
                          : 'Try clearing your search or filter selections.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (provider.totalCount == 0)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1D3E5E),
                        ),
                        onPressed: () => MistakeEditorSheet.show(context),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Log Your First Mistake'),
                      )
                    else
                      OutlinedButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          provider.clearFilters();
                        },
                        child: const Text('Clear Filters'),
                      ),
                  ],
                ),
              )
            else
              for (int i = 0; i < items.length; i++) ...[
                MistakeCard(
                  mistake: items[i],
                  subject: _findSubject(subjects, items[i].subjectId),
                  hideSolution: provider.hideSolutions,
                  onCycleStatus: () => provider.cycleStatus(items[i]),
                  onAskInCircle: () => AskInCircleSheet.show(
                    context,
                    mistake: items[i],
                    subject: _findSubject(subjects, items[i].subjectId),
                  ),
                  onEdit: () =>
                      MistakeEditorSheet.show(context, mistake: items[i]),
                  onDelete: () => _confirmDelete(items[i]),
                ),
                if (i < items.length - 1) const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}