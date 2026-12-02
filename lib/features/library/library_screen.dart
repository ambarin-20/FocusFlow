import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/attachment_downloader.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../models/library_file_model.dart';
import '../../providers/library_provider.dart';
import '../../providers/study_circle_provider.dart';

String _ago(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 30) return '${diff.inDays}d ago';
  return '${(diff.inDays / 30).floor()}mo ago';
}

({Color fg, Color bg, IconData icon}) _kindStyle(String kind) {
  switch (kind) {
    case 'PDF':
      return (
        fg: const Color(0xFFDC2626),
        bg: const Color(0xFFFEE2E2),
        icon: Icons.picture_as_pdf_rounded,
      );
    case 'Slides':
      return (
        fg: const Color(0xFFEA580C),
        bg: const Color(0xFFFFEDD5),
        icon: Icons.slideshow_rounded,
      );
    default:
      return (
        fg: const Color(0xFF2563EB),
        bg: const Color(0xFFE0ECFF),
        icon: Icons.description_rounded,
      );
  }
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openUpload() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _UploadSheet(),
    );
  }

  Future<void> _download(LibraryFileModel file) async {
    final provider = context.read<LibraryProvider>();
    if (!provider.isFree(file)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Use 1 download credit?'),
          content: Text(
            '"${file.title}" will be unlocked. You can download it again any time for free.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Download'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    try {
      final bytes = await provider.prepareDownload(file);
      final msg = await saveOrDownloadAttachment(
        bytes: bytes,
        fileName: file.fileName,
        extension: file.extension,
      );
      if (!mounted) return;
      showAppSnackBar(context, msg ?? 'Saved ${file.fileName}');
    } on LibraryException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not save the file on this device.',
        isError: true,
      );
    }
  }

  Future<void> _confirmDelete(LibraryFileModel file) async {
    final provider = context.read<LibraryProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this upload?'),
        content: Text(
          '"${file.title}" will be removed for everyone. Your earned credit stays.',
        ),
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
    if (ok != true) return;
    try {
      await provider.deleteFile(file);
      if (!mounted) return;
      showAppSnackBar(context, 'Upload deleted');
    } on LibraryException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LibraryProvider>();
    final files = provider.visibleFiles;
    final filtered =
        provider.typeFilter != 'all' || _searchCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Library',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Books, PDFs and slides shared by students',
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
                  onPressed: _openUpload,
                  icon: const Icon(Icons.upload_rounded, size: 19),
                  label: const Text(
                    'Upload',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _CreditsCard(credits: provider.credits),
            const SizedBox(height: 14),
            TextField(
              controller: _searchCtrl,
              onChanged: provider.setQuery,
              decoration: InputDecoration(
                hintText: 'Search title, subject or uploader',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in const {
                  'all': 'All',
                  'pdf': 'PDF',
                  'slides': 'Slides',
                  'document': 'Docs',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: provider.typeFilter == entry.key,
                    onSelected: (_) => provider.setTypeFilter(entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (provider.loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (provider.error != null)
              _MessageCard(
                icon: Icons.error_outline_rounded,
                title: 'Library unavailable',
                body: provider.error!,
              )
            else if (files.isEmpty)
              _MessageCard(
                icon: Icons.local_library_rounded,
                title: filtered ? 'No files match' : 'The library is empty',
                body: filtered
                    ? 'Try a different search or filter.'
                    : 'Be the first to share a PDF or slides. You get a download credit for every upload.',
              )
            else
              for (final f in files)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _FileTile(
                    file: f,
                    isMine: provider.isMine(f),
                    isFree: provider.isFree(f),
                    canSpend: provider.credits.available > 0,
                    busy: provider.isBusy(f.id),
                    onDownload: () => _download(f),
                    onDelete: () => _confirmDelete(f),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _CreditsCard extends StatelessWidget {
  const _CreditsCard({required this.credits});

  final LibraryCredits credits;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      tiltIntensity: 0.10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0ECFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${credits.available}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1D3E5E),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Download credits',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Upload 1 file to earn 1 credit',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Pill(label: 'Uploaded', value: '${credits.uploads}'),
              const SizedBox(width: 8),
              _Pill(label: 'Unlocked', value: '${credits.unlocks}'),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Your own files and files you already unlocked are always free to download again.',
            style: TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: Color(0xFF334155),
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: const Color(0xFF64748B)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.file,
    required this.isMine,
    required this.isFree,
    required this.canSpend,
    required this.busy,
    required this.onDownload,
    required this.onDelete,
  });

  final LibraryFileModel file;
  final bool isMine;
  final bool isFree;
  final bool canSpend;
  final bool busy;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final style = _kindStyle(file.kind);
    final canTap = isFree || canSpend;
    final subject = file.subject.isEmpty ? '' : ' \u2022 ${file.subject}';
    final who = isMine ? 'you' : file.uploaderName;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: style.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(style.icon, color: style.fg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${file.kind} \u2022 ${file.formattedSize}$subject',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'by $who \u2022 ${_ago(file.createdAt)} \u2022 ${file.downloads} downloads',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              if (isMine)
                IconButton(
                  tooltip: 'Delete my upload',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFDC2626),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1D3E5E),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: (busy || !canTap) ? null : onDownload,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      isFree ? Icons.download_rounded : Icons.lock_open_rounded,
                      size: 18,
                    ),
              label: Text(
                !canTap
                    ? 'Upload a file to unlock'
                    : (isFree ? 'Download' : 'Download \u2022 1 credit'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadSheet extends StatefulWidget {
  const _UploadSheet();

  @override
  State<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<_UploadSheet> {
  final _title = TextEditingController();
  final _subject = TextEditingController();
  Uint8List? _bytes;
  String _name = '';
  String _ext = '';

  @override
  void dispose() {
    _title.dispose();
    _subject.dispose();
    super.dispose();
  }

  String _stripExt(String name) {
    final i = name.lastIndexOf('.');
    return i > 0 ? name.substring(0, i) : name;
  }

  Future<void> _pick() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (files.isEmpty) return;
      final f = files.first;
      final ext = (f.extension ?? '').toLowerCase();
      if (!kLibraryExtensions.contains(ext)) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          'Only PDF, PPT, PPTX, DOC and DOCX files are allowed.',
          isError: true,
        );
        return;
      }
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      if (bytes.length > kLibraryMaxBytes) {
        showAppSnackBar(context, 'File is larger than 30 MB.', isError: true);
        return;
      }
      setState(() {
        _bytes = bytes;
        _name = f.name;
        _ext = ext;
        if (_title.text.trim().isEmpty) _title.text = _stripExt(f.name);
      });
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Could not read that file.', isError: true);
    }
  }

  Future<void> _submit() async {
    final bytes = _bytes;
    if (bytes == null) {
      showAppSnackBar(context, 'Choose a file first.', isError: true);
      return;
    }
    final provider = context.read<LibraryProvider>();
    final userName = context.read<StudyCircleProvider>().currentUserName;
    try {
      await provider.upload(
        uploaderName: userName,
        title: _title.text,
        subject: _subject.text,
        fileName: _name,
        extension: _ext,
        bytes: bytes,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppSnackBar(context, 'Uploaded. You earned 1 download credit.');
    } on LibraryException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LibraryProvider>();
    final uploading = provider.uploading;

    return PopScope(
      canPop: !uploading,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Share a file',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                const Text(
                  'PDF, PPT, PPTX, DOC or DOCX, up to 30 MB. You earn 1 download credit.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: uploading ? null : _pick,
                  icon: const Icon(Icons.attach_file_rounded),
                  label: Text(
                    _bytes == null
                        ? 'Choose file'
                        : '$_name (${(_bytes!.length / 1024).round()} KB)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  enabled: !uploading,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _subject,
                  enabled: !uploading,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Subject or course (optional)',
                    hintText: 'e.g. CSE225',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (uploading) ...[
                  LinearProgressIndicator(value: provider.uploadProgress),
                  const SizedBox(height: 6),
                  Text(
                    'Uploading ${(provider.uploadProgress * 100).round()}%. Keep this open.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1D3E5E),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: uploading ? null : _submit,
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: const Text(
                      'Upload',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
