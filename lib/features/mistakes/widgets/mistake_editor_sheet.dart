import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../models/mistake_model.dart';
import '../../../models/study_circle_model.dart';
import '../../../models/subject_model.dart';
import '../../../providers/mistake_provider.dart';
import '../../../providers/subject_provider.dart';

Future<Uint8List> _compressMistakeImageBytes(Uint8List rawBytes) async {
  for (final width in [640, 420]) {
    try {
      final codec = await ui.instantiateImageCodec(
        rawBytes,
        targetWidth: width,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData != null) {
        final out = byteData.buffer.asUint8List();
        if (out.length <= 160 * 1024 || width == 420) {
          return out.length < rawBytes.length ? out : rawBytes;
        }
      }
    } catch (_) {
      break;
    }
  }
  return rawBytes;
}

class MistakeEditorSheet extends StatefulWidget {
  const MistakeEditorSheet({super.key, this.mistake});

  final MistakeModel? mistake;

  static Future<void> show(BuildContext context, {MistakeModel? mistake}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MistakeEditorSheet(mistake: mistake),
    );
  }

  @override
  State<MistakeEditorSheet> createState() => _MistakeEditorSheetState();
}

class _MistakeEditorSheetState extends State<MistakeEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _questionCtrl;
  late final TextEditingController _chapterCtrl;
  late final TextEditingController _wrongCtrl;
  late final TextEditingController _solutionCtrl;
  late final TextEditingController _takeawayCtrl;

  String? _selectedSubjectId;
  late MistakeReason _reason;
  late MistakeStatus _status;
  final List<String> _imageBase64List = [];
  final List<CircleAttachment> _attachments = [];
  bool _pickingMedia = false;

  static const int _maxTotalRawBytes = 20 * 1024 * 1024;
  static const int _maxInlineImagesBytes = 650 * 1024;

  bool get _isEditing => widget.mistake != null;

  @override
  void initState() {
    super.initState();
    final m = widget.mistake;
    _questionCtrl = TextEditingController(text: m?.question ?? '');
    _chapterCtrl = TextEditingController(text: m?.chapter ?? '');
    _wrongCtrl = TextEditingController(text: m?.wrongAttempt ?? '');
    _solutionCtrl = TextEditingController(text: m?.correctSolution ?? '');
    _takeawayCtrl = TextEditingController(text: m?.keyTakeaway ?? '');
    _selectedSubjectId = m?.subjectId;
    _reason = m?.reason ?? MistakeReason.conceptGap;
    _status = m?.status ?? MistakeStatus.needsReview;
    if (m != null) {
      _imageBase64List.addAll(m.imageBase64List);
      _attachments.addAll(m.attachments);
    }
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    _chapterCtrl.dispose();
    _wrongCtrl.dispose();
    _solutionCtrl.dispose();
    _takeawayCtrl.dispose();
    super.dispose();
  }

  int _currentImagesBytes() {
    int total = 0;
    for (final img in _imageBase64List) {
      total += ((img.length * 3) / 4).round();
    }
    return total;
  }

  int _currentTotalBytes() {
    int total = _currentImagesBytes();
    for (final att in _attachments) {
      total += att.sizeBytes;
    }
    return total;
  }

  Future<void> _pickMultiplePhotos() async {
    if (_pickingMedia) return;
    setState(() => _pickingMedia = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickMultiImage(
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 72,
      );
      if (picked.isEmpty) return;

      int imgBytes = _currentImagesBytes();
      int totalBytes = _currentTotalBytes();
      int added = 0;

      for (final file in picked) {
        final raw = await file.readAsBytes();
        final bytes = await _compressMistakeImageBytes(raw);
        if (imgBytes + bytes.length > _maxInlineImagesBytes ||
            totalBytes + bytes.length > _maxTotalRawBytes) {
          if (mounted) {
            showAppSnackBar(
              context,
              'Photo storage limit reached for this entry.',
              isError: true,
            );
          }
          break;
        }
        imgBytes += bytes.length;
        totalBytes += bytes.length;
        _imageBase64List.add(base64Encode(bytes));
        added++;
      }

      if (added > 0 && mounted) {
        setState(() {});
        showAppSnackBar(
          context,
          added == 1 ? '1 photo attached' : '$added photos attached',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not pick photos', isError: true);
      }
    } finally {
      if (mounted) setState(() => _pickingMedia = false);
    }
  }

  Future<void> _captureCameraPhoto() async {
    if (_pickingMedia) return;
    setState(() => _pickingMedia = true);
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 72,
      );
      if (photo == null) return;
      final raw = await photo.readAsBytes();
      final bytes = await _compressMistakeImageBytes(raw);
      if (_currentImagesBytes() + bytes.length > _maxInlineImagesBytes) {
        if (mounted) {
          showAppSnackBar(
            context,
            'Photo storage limit reached for this entry.',
            isError: true,
          );
        }
        return;
      }
      if (mounted) {
        setState(() => _imageBase64List.add(base64Encode(bytes)));
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not open camera', isError: true);
      }
    } finally {
      if (mounted) setState(() => _pickingMedia = false);
    }
  }

  Future<void> _pickFileAttachments() async {
    if (_pickingMedia) return;
    setState(() => _pickingMedia = true);
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (files.isEmpty) return;

      int runningBytes = _currentTotalBytes();
      int added = 0;

      for (final f in files) {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        if (runningBytes + bytes.length > _maxTotalRawBytes) {
          if (mounted) {
            showAppSnackBar(
              context,
              'File "${f.name}" exceeds 20 MB entry limit.',
              isError: true,
            );
          }
          continue;
        }
        runningBytes += bytes.length;
        _attachments.add(
          CircleAttachment(
            name: f.name,
            extension: (f.extension ?? '').toLowerCase(),
            sizeBytes: bytes.length,
            base64Data: base64Encode(bytes),
          ),
        );
        added++;
      }

      if (added > 0 && mounted) {
        setState(() {});
        showAppSnackBar(
          context,
          added == 1 ? '1 file attached' : '$added files attached',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not attach file', isError: true);
      }
    } finally {
      if (mounted) setState(() => _pickingMedia = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<MistakeProvider>();
    final ok = _isEditing
        ? await provider.updateMistake(
            existing: widget.mistake!,
            question: _questionCtrl.text,
            subjectId: _selectedSubjectId,
            chapter: _chapterCtrl.text,
            reason: _reason,
            status: _status,
            wrongAttempt: _wrongCtrl.text,
            correctSolution: _solutionCtrl.text,
            keyTakeaway: _takeawayCtrl.text,
            imageBase64List: List<String>.of(_imageBase64List),
            attachments: List<CircleAttachment>.of(_attachments),
          )
        : await provider.addMistake(
            question: _questionCtrl.text,
            subjectId: _selectedSubjectId,
            chapter: _chapterCtrl.text,
            reason: _reason,
            status: _status,
            wrongAttempt: _wrongCtrl.text,
            correctSolution: _solutionCtrl.text,
            keyTakeaway: _takeawayCtrl.text,
            imageBase64List: List<String>.of(_imageBase64List),
            attachments: List<CircleAttachment>.of(_attachments),
          );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      showAppSnackBar(
        context,
        _isEditing ? 'Mistake updated' : 'Mistake logged to notebook',
      );
    } else {
      showAppSnackBar(
        context,
        provider.actionError ?? 'Could not save mistake',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = context.watch<SubjectProvider>().subjects;
    final isSaving = context.watch<MistakeProvider>().isSaving;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final validSubjectId = subjects.any((s) => s.id == _selectedSubjectId)
        ? _selectedSubjectId
        : null;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0ECFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.psychology_alt_rounded,
                        color: Color(0xFF1D3E5E),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEditing ? 'Edit Mistake' : 'Log a Mistake',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const Text(
                            'Capture problem, multiple photos & study files',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Question / Topic
                TextFormField(
                  controller: _questionCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Question or Problem Topic *',
                    hintText: 'e.g., Integration by parts sign error in Q4',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Please enter the question or topic'
                      : null,
                ),
                const SizedBox(height: 12),

                // Subject + Chapter row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String?>(
                        initialValue: validSubjectId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Subject',
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('General / Unassigned'),
                          ),
                          for (final SubjectModel s in subjects)
                            DropdownMenuItem<String?>(
                              value: s.id,
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: s.colorValue,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      s.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _selectedSubjectId = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _chapterCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Chapter / Tag',
                          hintText: 'Ch. 3',
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Root-cause reason chips
                const Text(
                  'Why did this mistake happen?',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in MistakeReason.values)
                      ChoiceChip(
                        selected: _reason == r,
                        showCheckmark: false,
                        avatar: Icon(r.icon, size: 15, color: r.color),
                        label: Text(
                          r.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _reason == r
                                ? r.color
                                : const Color(0xFF475569),
                          ),
                        ),
                        selectedColor: r.bgColor,
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: BorderSide(
                          color: _reason == r ? r.color : Colors.transparent,
                        ),
                        onSelected: (_) => setState(() => _reason = r),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Wrong Attempt
                TextFormField(
                  controller: _wrongCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'My Mistake (What went wrong)',
                    hintText: 'Write your wrong step or misconception...',
                    filled: true,
                    fillColor: const Color(0xFFFEF2F2),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Correct Solution
                TextFormField(
                  controller: _solutionCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Correct Solution & Explanation',
                    hintText: 'Write the right steps or formula...',
                    filled: true,
                    fillColor: const Color(0xFFECFDF5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Key Takeaway
                TextFormField(
                  controller: _takeawayCtrl,
                  decoration: InputDecoration(
                    labelText: 'Golden Rule / Takeaway to Remember',
                    hintText: 'e.g., Always check boundary limits first!',
                    prefixIcon: const Icon(
                      Icons.tips_and_updates_rounded,
                      color: Color(0xFFD97706),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFFFBEB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Status selector
                DropdownButtonFormField<MistakeStatus>(
                  initialValue: _status,
                  decoration: InputDecoration(
                    labelText: 'Mastery Status',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: [
                    for (final s in MistakeStatus.values)
                      DropdownMenuItem<MistakeStatus>(
                        value: s,
                        child: Row(
                          children: [
                            Icon(s.icon, size: 16, color: s.color),
                            const SizedBox(width: 6),
                            Text(
                              s.label,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _status = v);
                  },
                ),
                const SizedBox(height: 14),

                // Media & File Attachments toolbar
                const Text(
                  'Photos & File Attachments',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _pickingMedia ? null : _pickMultiplePhotos,
                      icon: const Icon(
                        Icons.photo_library_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _imageBase64List.isEmpty
                            ? 'Add Photos'
                            : 'Photos (${_imageBase64List.length})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _pickingMedia ? null : _captureCameraPhoto,
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text(
                        'Camera',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _pickingMedia ? null : _pickFileAttachments,
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: Text(
                        _attachments.isEmpty
                            ? 'Attach Files'
                            : 'Files (${_attachments.length})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),

                // Multiple Image Thumbnails Preview
                if (_imageBase64List.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 96,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _imageBase64List.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                base64Decode(_imageBase64List[idx]),
                                width: 96,
                                height: 96,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: InkWell(
                                onTap: () => setState(
                                  () => _imageBase64List.removeAt(idx),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],

                // Attached Files Preview
                if (_attachments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (int idx = 0; idx < _attachments.length; idx++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.insert_drive_file_outlined,
                              size: 18,
                              color: Color(0xFF1D3E5E),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _attachments[idx].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    _attachments[idx].formattedSize,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(
                                () => _attachments.removeAt(idx),
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],

                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1D3E5E),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: isSaving ? null : _save,
                    icon: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _isEditing ? 'Save Changes' : 'Save to Mistake Log',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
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