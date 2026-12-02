import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../core/widgets/user_avatar_widget.dart';
import '../../providers/auth_provider.dart';
import 'account_privacy_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _customUniversityCtrl;
  late final TextEditingController _customDepartmentCtrl;

  String? _selectedUniversity;
  String? _selectedDepartment;
  String _semester = '1st Semester';
  String _photoBase64 = '';
  bool _pickingPhoto = false;
  bool _saving = false;

  static const _universities = <String>[
    'Notre Dame University Bangladesh',
    'North South University',
    'BRAC University',
    'American International University-Bangladesh',
    'Independent University, Bangladesh',
    'East West University',
    'Stamford University Bangladesh',
    'Others',
  ];

  static const _departments = <String>[
    'Computer Science & Engineering (CSE)',
    'Business Administration (BBA)',
    'English Language & Literature (ELL)',
    'Laws (LLB)',
    'Economics',
    'Electrical & Electronic Engineering (EEE)',
    'Microbiology',
    'Pharmacy',
    'Others',
  ];

  static const _semesters = <String>[
    '1st Semester',
    '2nd Semester',
    '3rd Semester',
    '4th Semester',
    '5th Semester',
    '6th Semester',
    '7th Semester',
    '8th Semester',
    'Graduate',
  ];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final profile = auth.profile;
    _nameCtrl = TextEditingController(text: auth.displayName);
    _bioCtrl = TextEditingController(text: profile?.bio ?? '');

    final savedUni = (profile?.university ?? '').trim();
    if (savedUni.isEmpty) {
      _selectedUniversity = null;
      _customUniversityCtrl = TextEditingController();
    } else if (_universities.contains(savedUni) && savedUni != 'Others') {
      _selectedUniversity = savedUni;
      _customUniversityCtrl = TextEditingController();
    } else {
      _selectedUniversity = 'Others';
      _customUniversityCtrl = TextEditingController(text: savedUni);
    }

    final savedDept = (profile?.department ?? '').trim();
    if (savedDept.isEmpty) {
      _selectedDepartment = null;
      _customDepartmentCtrl = TextEditingController();
    } else if (_departments.contains(savedDept) && savedDept != 'Others') {
      _selectedDepartment = savedDept;
      _customDepartmentCtrl = TextEditingController();
    } else {
      _selectedDepartment = 'Others';
      _customDepartmentCtrl = TextEditingController(text: savedDept);
    }

    _photoBase64 = profile?.photoBase64 ?? '';
    final savedSem = profile?.semester ?? '1st Semester';
    _semester = _semesters.contains(savedSem) ? savedSem : '1st Semester';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _customUniversityCtrl.dispose();
    _customDepartmentCtrl.dispose();
    super.dispose();
  }

  Future<Uint8List> _resizeForAvatar(Uint8List rawBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        rawBytes,
        targetWidth: 240,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData != null) {
        return byteData.buffer.asUint8List();
      }
    } catch (_) {}
    return rawBytes;
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      final rawBytes = await picked.readAsBytes();
      if (rawBytes.isEmpty) {
        if (mounted) {
          showAppSnackBar(
            context,
            'Selected file is empty. Please choose a valid image.',
            isError: true,
          );
        }
        return;
      }

      final resizedBytes = await _resizeForAvatar(rawBytes);
      if (resizedBytes.lengthInBytes > 750 * 1024) {
        if (mounted) {
          showAppSnackBar(
            context,
            'Image is still too large after compression. Please pick another photo.',
            isError: true,
          );
        }
        return;
      }

      if (!mounted) return;
      setState(() {
        _photoBase64 = base64Encode(resizedBytes);
      });
      showAppSnackBar(
        context,
        'Photo selected! Tap Save Changes to update everywhere.',
      );
    } on MissingPluginException {
      if (mounted) {
        showAppSnackBar(
          context,
          'Please stop and re-run the app once to activate photo picker.',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Could not load photo ($e). Try JPG or PNG.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    final finalUniversity = _selectedUniversity == 'Others'
        ? _customUniversityCtrl.text.trim()
        : (_selectedUniversity ?? '');
    final finalDepartment = _selectedDepartment == 'Others'
        ? _customDepartmentCtrl.text.trim()
        : (_selectedDepartment ?? '');

    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfileFields({
      'name': _nameCtrl.text.trim(),
      'bio': _bioCtrl.text.trim(),
      'university': finalUniversity,
      'department': finalDepartment,
      'semester': _semester,
      'photoBase64': _photoBase64,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showAppSnackBar(
        context,
        'Profile & photo updated across FocusFlow!',
      );
      Navigator.of(context).pop();
    } else {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not save profile.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final isDark = theme.brightness == Brightness.dark;
    final headerFg = isDark ? Colors.white : const Color(0xFF14243B);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark
            ? theme.colorScheme.surface
            : const Color(0xFFDCEBFF),
        foregroundColor: headerFg,
        iconTheme: IconThemeData(color: headerFg),
        elevation: 0,
        title: Text(
          'Edit Profile',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 20,
            color: headerFg,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: _saving ? null : _save,
              child: CircleAvatar(
                radius: 17,
                backgroundColor: theme.colorScheme.primary,
                child: _saving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            // Sky Banner + Avatar + Change Photo
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(26),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? [
                          theme.colorScheme.surface,
                          theme.colorScheme.primary.withValues(alpha: 0.2),
                        ]
                      : const [
                          Color(0xFFDCEBFF),
                          Color(0xFFBFD9FF),
                        ],
                ),
              ),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _pickingPhoto ? null : _pickPhoto,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        UserAvatarWidget(
                          name: _nameCtrl.text,
                          photoBase64: _photoBase64,
                          photoUrl: auth.photoUrl,
                          avatarId: auth.profile?.avatarId,
                          radius: 44,
                          borderWidth: 3.5,
                          borderColor: Colors.white,
                        ),
                        Positioned(
                          right: -2,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                            child: _pickingPhoto
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: _pickingPhoto ? null : _pickPhoto,
                        icon: const Icon(Icons.photo_library_outlined, size: 17),
                        label: Text(
                          _pickingPhoto ? 'Opening...' : 'Change Photo',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (_photoBase64.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => _photoBase64 = ''),
                          child: const Text(
                            'Remove',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Personal Information
            Row(
              children: [
                Icon(
                  Icons.person_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Personal Information',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    onChanged: (_) => setState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter your full name'
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: auth.email,
                    readOnly: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AccountPrivacyScreen(),
                      ),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(Icons.email_outlined),
                      suffixIcon: Icon(Icons.lock_outline, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bioCtrl,
                    maxLength: 100,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Bio',
                      hintText: 'CSE student | Learning something new every day.',
                      prefixIcon: Icon(Icons.auto_awesome_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Academic Information
            Row(
              children: [
                Icon(
                  Icons.school_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Academic Information',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedUniversity,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'University',
                      hintText: 'Select your university',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),
                    items: _universities
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(
                              u,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedUniversity = v;
                      });
                    },
                  ),
                  if (_selectedUniversity == 'Others') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _customUniversityCtrl,
                      validator: (v) {
                        if (_selectedUniversity == 'Others' &&
                            (v == null || v.trim().isEmpty)) {
                          return 'Please enter your university name';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Enter University Name',
                        hintText: 'Type your university full name',
                        prefixIcon: Icon(Icons.edit_location_alt_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedDepartment,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Department',
                      hintText: 'Select your department',
                      prefixIcon: Icon(Icons.menu_book_outlined),
                    ),
                    items: _departments
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(
                              d,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedDepartment = v;
                      });
                    },
                  ),
                  if (_selectedDepartment == 'Others') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _customDepartmentCtrl,
                      validator: (v) {
                        if (_selectedDepartment == 'Others' &&
                            (v == null || v.trim().isEmpty)) {
                          return 'Please enter your department name';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Enter Department Name',
                        hintText: 'Type your department name',
                        prefixIcon: Icon(Icons.edit_note_rounded),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _semester,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Current Semester',
                      prefixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    items: _semesters
                        .map(
                          (s) => DropdownMenuItem(value: s, child: Text(s)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _semester = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_rounded),
                label: Text(
                  _saving ? 'Saving...' : 'Save Changes',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
