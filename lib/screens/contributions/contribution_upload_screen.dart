import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/services/contributions_service.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The upload form.
///
/// A student picks the subject the material belongs to, says what kind of
/// material it is, writes a title and attaches the PDF. The file is uploaded
/// to the file store and the description to Firestore, where a moderator
/// decides about it.
class ContributionUploadScreen extends StatefulWidget {
  const ContributionUploadScreen({
    super.key,
    this.repository,
    this.profile,
  });

  /// Injected in tests; the screen creates a Firestore one otherwise.
  final ContributionsRepository? repository;

  /// The signed-in student.
  final UserProfile? profile;

  @override
  State<ContributionUploadScreen> createState() =>
      _ContributionUploadScreenState();
}

class _ContributionUploadScreenState extends State<ContributionUploadScreen> {
  /// The biggest file the server accepts.
  static const int maxFileSize = 20 * 1024 * 1024;

  late final ContributionsRepository _repository =
      widget.repository ?? ContributionsService();
  final MaterialService _materials = MaterialService();

  String _branch = '';
  String _branchSlug = '';
  String _semester = '';
  List<String> _semesters = <String>[];
  Subject? _subject;
  ContributionType _type = ContributionType.notes;
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String _year = '';
  PlatformFile? _file;
  bool _rights = false;
  bool _busy = false;
  bool _loadingSubjects = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final UserProfile? profile = widget.profile;
    _branch = profile?.branch ?? '';
    _branchSlug = profile?.branchSlug ?? '';
    _semester = profile?.semester ?? '';
    _year = '${DateTime.now().year}';
    _loadSemesters();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadSemesters() async {
    if (_branchSlug.isEmpty) return;
    setState(() => _loadingSubjects = true);
    try {
      final List<String> semesters = await _materials.getAvailableSemesters(
        _branchSlug,
      );
      if (!mounted) return;
      setState(() {
        _semesters = semesters;
        _loadingSubjects = false;
        if (_semester.isEmpty && semesters.isNotEmpty) {
          _semester = semesters.first;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSubjects = false);
    }
  }

  Future<void> _pickSubject() async {
    if (_branchSlug.isEmpty || _semester.isEmpty) return;
    setState(() => _loadingSubjects = true);
    List<Subject> subjects = <Subject>[];
    try {
      subjects = await _materials.getSubjects(
        branchSlug: _branchSlug,
        semester: _semester,
        branchName: _branch,
      );
    } catch (_) {
      subjects = <Subject>[];
    }
    if (!mounted) return;
    setState(() => _loadingSubjects = false);

    final Subject? picked = await showModalBottomSheet<Subject>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (BuildContext context) => _SubjectPicker(subjects: subjects),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _subject = picked;
      _title.text = _title.text.isEmpty ? picked.name : _title.text;
    });
  }

  Future<void> _pickFile() async {
    List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['pdf'],
      );
    } catch (_) {
      files = const <PlatformFile>[];
    }
    if (files.isEmpty || !mounted) return;

    final PlatformFile file = files.first;
    final int size = file.lengthSync() ?? 0;
    if (size > maxFileSize) {
      setState(() {
        _error = 'That file is ${_readableSize(size)}. The limit is 20 MB.';
      });
      return;
    }
    setState(() {
      _file = file;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final UserProfile? profile = widget.profile;
    final Subject? subject = _subject;
    final PlatformFile? file = _file;
    if (profile == null || subject == null || file == null) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Give the material a title.');
      return;
    }
    if (!_rights) {
      setState(() => _error = 'Confirm that you may share this material.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repository.submit(
        ContributionDraft(
          subjectCode: subject.code,
          subjectName: subject.name,
          branch: _branch,
          sem: _semester,
          type: _type,
          title: _title.text.trim(),
          year: _year,
          description: _description.text.trim(),
          fileName: file.name,
          filePath: file.path ?? '',
          fileSize: file.lengthSync() ?? 0,
        ),
        uid: profile.uid,
        displayName: profile.username,
        email: profile.email,
        college: profile.course,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppSnack(
        context,
        'Sent for review. You will see it under My uploads.',
        icon: Icons.cloud_done_outlined,
        accent: AppColors.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ContributionException
            ? error.message
            : 'Could not send that file. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canSubmit = _subject != null && _file != null && !_busy;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(title: const Text('Upload material')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.huge,
        ),
        children: <Widget>[
          if (_branchSlug.isEmpty)
            const AppInlineNotice(
              message: 'Set your course and branch first — the drawer has '
                  '“Change course or branch”.',
              icon: Icons.info_outline_rounded,
            )
          else ...<Widget>[
            SectionHeader(
              title: 'Subject',
              subtitle: _semester.isEmpty
                  ? 'Which subject does this material belong to?'
                  : 'Sem $_semester · ${_branch.isEmpty ? _branchSlug : _branch}',
            ),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      for (final String semester in _semesters)
                        ChoiceChip(
                          label: Text('Sem $semester'),
                          selected: semester == _semester,
                          onSelected: (bool selected) {
                            if (!selected) return;
                            setState(() {
                              _semester = semester;
                              _subject = null;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    background: context.surfaceAlt,
                    onTap: _loadingSubjects ? null : _pickSubject,
                    child: Row(
                      children: <Widget>[
                        AppIcon(
                          Icons.folder_open_outlined,
                          size: 18,
                          color: context.muted,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            _subject == null
                                ? 'Choose the subject'
                                : _subject!.code.isEmpty
                                    ? _subject!.name
                                    : '${_subject!.code} · ${_subject!.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodyMedium,
                          ),
                        ),
                        const AppIcon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(
              title: 'What is it?',
              subtitle: 'This decides where the file shows up.',
            ),
            AppCard(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (final ContributionType type in ContributionType.values)
                    ChoiceChip(
                      avatar: AppIcon(
                        type.icon,
                        size: 15,
                        color: _type == type
                            ? context.cs.primary
                            : context.muted,
                      ),
                      label: Text(type.label),
                      selected: _type == type,
                      onSelected: (bool selected) {
                        if (!selected) return;
                        setState(() => _type = type);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Details'),
            AppCard(
              child: Column(
                children: <Widget>[
                  TextField(
                    controller: _title,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Unit 3 notes with diagrams',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: _year,
                    decoration: const InputDecoration(labelText: 'Year'),
                    items: <DropdownMenuItem<String>>[
                      for (int year = DateTime.now().year;
                          year > DateTime.now().year - 6;
                          year--)
                        DropdownMenuItem<String>(value: '$year', child: Text('$year')),
                    ],
                    onChanged: (String? value) {
                      if (value == null) return;
                      setState(() => _year = value);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'What is inside the file?',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'The file'),
            AppCard(
              onTap: _busy ? null : _pickFile,
              child: Row(
                children: <Widget>[
                  GradientIconTile(
                    icon: _file == null
                        ? Icons.picture_as_pdf_outlined
                        : Icons.check_circle_outline_rounded,
                    color: _file == null ? AppColors.danger : AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _file?.name ?? 'Choose a PDF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _file == null
                              ? 'Up to 20 MB'
                              : _readableSize(_file!.lengthSync() ?? 0),
                          style: context.tt.bodySmall!.copyWith(
                            color: context.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const AppIcon(Icons.upload_file_rounded, size: 18),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Checkbox(
                    value: _rights,
                    onChanged: (bool? value) {
                      setState(() => _rights = value ?? false);
                    },
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'This is my own material (or I have the right to share '
                      'it), and I allow Khudkibook to publish it for students.',
                      style: context.tt.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              AppInlineNotice(
                message: _error!,
                icon: Icons.error_outline_rounded,
                color: AppColors.danger,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              onPressed: canSubmit ? _submit : null,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const AppIcon(Icons.send_rounded, size: 18),
              label: Text(_busy ? 'Sending…' : 'Send for review'),
            ),
          ],
        ],
      ),
    );
  }

  static String _readableSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// The sheet that lists the subjects of a branch and semester.
class _SubjectPicker extends StatefulWidget {
  const _SubjectPicker({required this.subjects});

  final List<Subject> subjects;

  @override
  State<_SubjectPicker> createState() => _SubjectPickerState();
}

class _SubjectPickerState extends State<_SubjectPicker> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<Subject> subjects = query.isEmpty
        ? widget.subjects
        : widget.subjects
            .where(
              (Subject subject) =>
                  subject.name.toLowerCase().contains(query) ||
                  subject.code.toLowerCase().contains(query),
            )
            .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: TextField(
                controller: _search,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search the subject',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (String value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: subjects.isEmpty
                  ? const AppEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No subject found',
                      subtitle: 'Try another name or code.',
                    )
                  : ListView.separated(
                      itemCount: subjects.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (BuildContext context, int index) {
                        final Subject subject = subjects[index];
                        return ListTile(
                          title: Text(subject.name),
                          subtitle: subject.code.isEmpty ? null : Text(subject.code),
                          onTap: () => Navigator.of(context).pop(subject),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
