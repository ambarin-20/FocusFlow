import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/aurora_glass_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../core/widgets/hover_scale.dart';
import '../../models/note_model.dart';
import '../../models/subject_model.dart';
import '../../providers/note_provider.dart';
import '../../providers/subject_provider.dart';
import 'widgets/note_card.dart';
import 'widgets/note_editor_sheet.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openEditor([NoteModel? note]) async {
    await NoteEditorSheet.show(context, note: note);
  }

  Future<void> _delete(NoteModel note) async {
    final provider = context.read<NoteProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete note?'),
        content: Text('"${note.title}" will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final ok = await provider.deleteNote(note.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      ok ? 'Note deleted' : (provider.actionError ?? 'Could not delete note.'),
      isError: !ok,
    );
  }

  void _openReader(NoteModel note, SubjectModel? subject) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final accent = subject?.colorValue ?? note.backgroundColor;
        final sheetBg = Color.lerp(Colors.white, accent, 0.14)!;
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          builder: (context, controller) => Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          subject == null ? 'General Note' : subject.name,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Edit note',
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _openEditor(note);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(22, 6, 22, 28),
                    children: [
                      Text(
                        note.title,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Updated ${DateFormat('MMM d, y • h:mm a').format(note.sortDate)} • ${note.wordCount} words',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      if (note.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final t in note.tags)
                              Chip(
                                label: Text('#$t'),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ],
                      const Divider(height: 24),
                      SelectableText(
                        note.content,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.65,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NoteProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;
    final subjectById = <String, SubjectModel>{
      for (final s in subjects) s.id: s,
    };
    final notes = provider.visibleNotes;

    Widget content;
    if (provider.isLoading) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (provider.error != null) {
      content = Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(provider.error!),
              const SizedBox(height: 8),
              TextButton(onPressed: provider.retry, child: const Text('Retry')),
            ],
          ),
        ),
      );
    } else if (provider.notes.isEmpty) {
      content = FadeSlideIn(
        child: _EmptyNotesCard(onAdd: () => _openEditor()),
      );
    } else if (notes.isEmpty) {
      content = AuroraGlassCard(
        accentColor: const Color(0xFF38BDF8),
        secondaryColor: const Color(0xFF6366F1),
        opacity: 0.90,
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 40,
              color: Color(0xFF38BDF8),
            ),
            const SizedBox(height: 10),
            Text(
              'No notes match your search or filter.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1020 ? 3 : (width >= 660 ? 2 : 1);
          const spacing = 14.0;
          final itemWidth =
              ((width - spacing * (columns - 1)) / columns).floorToDouble();

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (var i = 0; i < notes.length; i++)
                SizedBox(
                  width: itemWidth,
                  child: FadeSlideIn(
                    delay: Duration(milliseconds: math.min(i, 6) * 50),
                    child: NoteCard(
                      note: notes[i],
                      subject: subjectById[notes[i].subjectId],
                      onTap: () => _openReader(
                        notes[i],
                        subjectById[notes[i].subjectId],
                      ),
                      onTogglePin: () => provider.togglePin(notes[i]),
                      onEdit: () => _openEditor(notes[i]),
                      onDelete: () => _delete(notes[i]),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: _NotesHeroHeader(
            totalNotes: provider.notes.length,
            pinnedCount: provider.pinnedCount,
            totalWords: provider.totalWords,
            onCreate: () => _openEditor(),
          ),
        ),
        const SizedBox(height: 16),
        if (!provider.isLoading && provider.error == null) ...[
          FadeSlideIn(
            delay: const Duration(milliseconds: 70),
            child: AuroraGlassCard(
              accentColor: const Color(0xFF38BDF8),
              secondaryColor: const Color(0xFF6366F1),
              opacity: 0.90,
              radius: 18,
              padding: EdgeInsets.zero,
              child: TextField(
                controller: _searchController,
                onChanged: provider.setSearchQuery,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
                cursorColor: const Color(0xFF38BDF8),
                decoration: InputDecoration(
                  filled: false,
                  hintText: 'Search notes by title, keyword, or #tag...',
                  hintStyle: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF38BDF8),
                  ),
                  suffixIcon: provider.searchQuery.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            provider.setSearchQuery('');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FadeSlideIn(
            delay: const Duration(milliseconds: 110),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All (${provider.notes.length})',
                    selected:
                        provider.selectedFilter == NoteProvider.filterAll,
                    onTap: () => provider.setFilter(NoteProvider.filterAll),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Pinned (${provider.pinnedCount})',
                    icon: Icons.push_pin_rounded,
                    selected:
                        provider.selectedFilter == NoteProvider.filterPinned,
                    onTap: () => provider.setFilter(NoteProvider.filterPinned),
                  ),
                  for (final s in subjects) ...[
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: s.courseCode.isEmpty ? s.name : s.courseCode,
                      dotColor: s.colorValue,
                      selected: provider.selectedFilter == s.id,
                      onTap: () => provider.setFilter(s.id),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        content,
      ],
    );
  }
}

class _NotesHeroHeader extends StatelessWidget {
  const _NotesHeroHeader({
    required this.totalNotes,
    required this.pinnedCount,
    required this.totalWords,
    required this.onCreate,
  });

  final int totalNotes;
  final int pinnedCount;
  final int totalWords;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowTiltCard(radius: 24, padding: EdgeInsets.zero, tiltIntensity: 0.25, alwaysComet: true, cometHeadColor: const Color(0xFF38BDF8), cometTailColor: const Color(0xFF6C9BCF), child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B3045), Color(0xFF2A4866), Color(0xFF3B6188)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF213F59).withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -50,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF6C9BCF).withValues(alpha: 0.25),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_stories_rounded,
                              size: 13,
                              color: Color(0xFF7DD3FC),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'KNOWLEDGE VAULT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      HoverScale(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            minimumSize: const Size(40, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: onCreate,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'New Note',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Study Notes & Summaries',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Organize lecture summaries, formulas, and revision notes by subject.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroStatPill(
                        icon: Icons.description_outlined,
                        label: '$totalNotes ${totalNotes == 1 ? 'Note' : 'Notes'}',
                      ),
                      _HeroStatPill(
                        icon: Icons.push_pin_rounded,
                        label: '$pinnedCount Pinned',
                      ),
                      _HeroStatPill(
                        icon: Icons.edit_note_rounded,
                        label: '$totalWords Words',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF7DD3FC)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      backgroundColor: Colors.white.withValues(alpha: 0.82),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.text,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      avatar: icon != null
          ? Icon(
              icon,
              size: 15,
              color: selected ? Colors.white : AppColors.primary,
            )
          : (dotColor != null
              ? Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : dotColor,
                    shape: BoxShape.circle,
                  ),
                )
              : null),
      label: Text(label),
      onSelected: (value) => onTap(),
    );
  }
}

class _EmptyNotesCard extends StatelessWidget {
  const _EmptyNotesCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuroraGlassCard(
      accentColor: const Color(0xFF38BDF8),
      secondaryColor: const Color(0xFF6366F1),
      opacity: 0.90,
      radius: 24,
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.note_alt_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Your notebook is empty',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Save lecture summaries, formulas, and key exam concepts in one organized vault.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFFCBD5E1),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          HoverScale(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF38BDF8),
                foregroundColor: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
              ),
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(
                'Create First Note',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

