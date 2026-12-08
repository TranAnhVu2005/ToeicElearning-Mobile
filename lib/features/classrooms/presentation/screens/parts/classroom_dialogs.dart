part of '../classroom_detail_screen.dart';

/// Các hộp thoại, bottom sheet thao tác và luồng chấm điểm / nộp bài PDF của Lớp học.
extension _ClassroomDialogs on _ClassroomDetailScreenState {
  Future<void> _announce() async {
    if (_title.text.trim().isEmpty || _content.text.trim().isEmpty) {
      AppFeedback.toast(
        context,
        'Vui lòng nhập đầy đủ tiêu đề và nội dung thông báo.',
        type: FeedbackType.warning,
      );
      return;
    }
    try {
      await ref.read(classroomsRepositoryProvider).createAnnouncement(
            widget.classroomId,
            title: _title.text.trim(),
            content: _content.text.trim(),
          );
      _title.clear();
      _content.clear();
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã gửi thông báo và email tới học viên trong lớp.',
          type: FeedbackType.success,
        );
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _inviteMembers() async {
    final emailsCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mời học viên qua Gmail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailsCtrl,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Email, phân tách bằng dấu phẩy hoặc xuống dòng',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: msgCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Lời nhắn (tùy chọn)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Gửi lời mời'),
          ),
        ],
      ),
    );
    final rawEmails = emailsCtrl.text;
    final msg = msgCtrl.text.trim();
    emailsCtrl.dispose();
    msgCtrl.dispose();

    if (ok != true) return;
    final list = rawEmails
        .split(RegExp(r'[,;\s]+'))
        .map((e) => e.trim())
        .where((email) => email.contains('@'))
        .toSet()
        .toList();
    if (list.isEmpty || list.length > 100) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Vui lòng nhập từ 1 đến 100 địa chỉ email hợp lệ.',
          type: FeedbackType.warning,
        );
      }
      return;
    }
    try {
      await ref.read(classroomsRepositoryProvider).inviteMembers(
            widget.classroomId,
            emails: list,
            message: msg,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã gửi lời mời tới ${list.length} địa chỉ email.',
          type: FeedbackType.success,
        );
      }
      await _reloadMembers();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _editClass(Map<String, dynamic> cls) async {
    final nameCtrl = TextEditingController(text: '${cls['className'] ?? ''}');
    final descCtrl = TextEditingController(text: '${cls['description'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chỉnh sửa thông tin lớp'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Tên lớp'),
            ),
            TextField(
              controller: descCtrl,
              maxLength: 2000,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Mô tả'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    final newName = nameCtrl.text.trim();
    final newDesc = descCtrl.text.trim();
    nameCtrl.dispose();
    descCtrl.dispose();

    if (ok != true || newName.isEmpty) return;
    try {
      await ref.read(classroomsRepositoryProvider).updateClassroom(
            widget.classroomId,
            className: newName,
            description: newDesc,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã cập nhật thông tin lớp học.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _changeAppearance(Map<String, dynamic> cls) async {
    const colors = [
      '#1D4ED8',
      '#7C3AED',
      '#DB2777',
      '#DC2626',
      '#EA580C',
      '#16A34A',
      '#0891B2',
      '#475569',
    ];
    const presets = [
      ('Mặc định (Không ảnh)', ''),
      ('Mùa thu', 'preset:autumn'),
      ('Thư viện', 'preset:library'),
      ('Đại học', 'preset:campus'),
    ];
    var color = '${cls['themeColor'] ?? colors.first}';
    if (!colors.contains(color)) color = colors.first;
    final bannerCtrl = TextEditingController(text: '${cls['bannerUrl'] ?? ''}');
    var uploading = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Tùy chỉnh giao diện lớp'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Màu chủ đề',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: colors
                      .map(
                        (value) => InkWell(
                          onTap: () => setDialog(() => color = value),
                          child: CircleAvatar(
                            backgroundColor: Color(
                              int.parse(value.substring(1), radix: 16) |
                                  0xFF000000,
                            ),
                            child: color == value
                                ? const Icon(Icons.check, color: Colors.white)
                                : null,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ảnh bìa mẫu',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in presets)
                      ChoiceChip(
                        label: Text(preset.$1),
                        selected: bannerCtrl.text.trim() == preset.$2,
                        onSelected: (_) =>
                            setDialog(() => bannerCtrl.text = preset.$2),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bannerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL ảnh bìa (tùy chọn)',
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          final picked = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['jpg', 'jpeg', 'png'],
                            withData: true,
                          );
                          if (!mounted ||
                              picked == null ||
                              picked.files.single.bytes == null) {
                            return;
                          }
                          final file = picked.files.single;
                          if (file.size > 5 * 1024 * 1024) {
                            _showError(
                              StateError('Ảnh bìa không được vượt quá 5 MiB.'),
                            );
                            return;
                          }
                          setDialog(() => uploading = true);
                          try {
                            final url = await ref
                                .read(classroomsRepositoryProvider)
                                .uploadBannerImage(
                                  bytes: file.bytes!,
                                  filename: file.name,
                                  classroomId: widget.classroomId,
                                );
                            if (url.isNotEmpty) {
                              setDialog(() => bannerCtrl.text = url);
                            }
                          } catch (error) {
                            _showError(error);
                          } finally {
                            if (context.mounted) {
                              setDialog(() => uploading = false);
                            }
                          }
                        },
                  icon: const Icon(Icons.upload_file),
                  label: Text(
                    uploading ? 'Đang tải ảnh...' : 'Tải ảnh bìa lên',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: uploading ? null : () => Navigator.pop(context, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    final nextBanner = bannerCtrl.text.trim();
    bannerCtrl.dispose();

    if (ok != true) return;
    try {
      await ref.read(classroomsRepositoryProvider).updateAppearance(
            widget.classroomId,
            themeColor: color,
            bannerUrl: nextBanner.isEmpty ? null : nextBanner,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã cập nhật giao diện lớp.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _uploadMaterial() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;
    final file = result.files.single;
    if (file.size > 10 * 1024 * 1024) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Tệp PDF không được vượt quá 10 MiB.',
          type: FeedbackType.warning,
        );
      }
      return;
    }

    if (!mounted) return;
    final titleCtrl = TextEditingController(
      text: file.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), ''),
    );
    var notify = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Đăng tài liệu PDF'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Tên tài liệu'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Gửi thông báo tới học viên'),
                value: notify,
                onChanged: (v) => setDialog(() => notify = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tải lên'),
            ),
          ],
        ),
      ),
    );
    final docTitle = titleCtrl.text.trim();
    titleCtrl.dispose();
    if (ok != true) return;

    try {
      await ref.read(classroomsRepositoryProvider).uploadMaterial(
            widget.classroomId,
            title: docTitle.isEmpty ? file.name : docTitle,
            bytes: file.bytes!,
            filename: file.name,
            notify: notify,
            assignmentAttachment: false,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã tải tài liệu PDF lên lớp.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _previewPdfPath(String path, String title) async {
    try {
      final bytes =
          await ref.read(classroomsRepositoryProvider).getPrivateBytes(path);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfPreviewScreen(
            bytes: Uint8List.fromList(bytes),
            title: title,
          ),
        ),
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _downloadSignedUrl(String path) async {
    try {
      final url =
          await ref.read(classroomsRepositoryProvider).getDownloadUrl(path);
      if (url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _memberStatus(Map<String, dynamic> member, String status) async {
    try {
      await ref.read(classroomsRepositoryProvider).updateMemberStatus(
            widget.classroomId,
            '${member['id']}',
            status,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã cập nhật trạng thái thành viên.',
          type: FeedbackType.success,
        );
      }
      await _reloadMembers();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _createAssignment() async {
    final titleCtrl = TextEditingController();
    final instructionsCtrl = TextEditingController();
    String? selectedTest;
    String? selectedMaterial;
    String latePolicy = 'ACCEPT_AND_MARK_LATE';
    DateTime deadline = DateTimeUtils.nowInVietnam().add(
      const Duration(days: 7),
    );
    bool pdfMode = false;
    bool uploadingPdf = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Giao bài tập'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Tên bài tập'),
                ),
                TextField(
                  controller: instructionsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Hướng dẫn (tùy chọn)',
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final now = DateTimeUtils.nowInVietnam();
                    final chosenDate = await showDatePicker(
                      context: context,
                      initialDate: deadline,
                      firstDate: now.subtract(const Duration(days: 1)),
                      lastDate: now.add(const Duration(days: 730)),
                    );
                    if (chosenDate == null || !context.mounted) return;
                    final chosenTime = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(deadline),
                    );
                    setDialog(
                      () => deadline = DateTime(
                        chosenDate.year,
                        chosenDate.month,
                        chosenDate.day,
                        chosenTime?.hour ?? deadline.hour,
                        chosenTime?.minute ?? deadline.minute,
                      ),
                    );
                  },
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    'Hạn nộp: ${DateTimeUtils.formatDateTime(deadline)}',
                  ),
                ),
                SwitchListTile(
                  value: pdfMode,
                  onChanged: (value) => setDialog(() => pdfMode = value),
                  title: const Text('Giao bài tập dạng file PDF'),
                ),
                if (pdfMode) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedMaterial,
                    decoration: const InputDecoration(
                      labelText: 'Chọn PDF sẵn có hoặc tải mới',
                    ),
                    items: _materials
                        .map(
                          (m) => DropdownMenuItem(
                            value: '${m['id']}',
                            child: Text('${m['title'] ?? 'Tài liệu'}'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => selectedMaterial = value,
                  ),
                  TextButton.icon(
                    onPressed: uploadingPdf
                        ? null
                        : () async {
                            final picked = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['pdf'],
                              withData: true,
                            );
                            if (picked == null ||
                                picked.files.single.bytes == null) {
                              return;
                            }
                            final file = picked.files.single;
                            if (file.size > 10 * 1024 * 1024) {
                              _showError(
                                StateError(
                                  'Tệp PDF không được vượt quá 10 MiB.',
                                ),
                              );
                              return;
                            }
                            setDialog(() => uploadingPdf = true);
                            try {
                              final uploaded = await ref
                                  .read(classroomsRepositoryProvider)
                                  .uploadMaterial(
                                    widget.classroomId,
                                    title: file.name,
                                    bytes: file.bytes!,
                                    filename: file.name,
                                    notify: false,
                                    assignmentAttachment: true,
                                  );
                              setDialog(() {
                                selectedMaterial = uploaded['id']?.toString();
                              });
                            } catch (e) {
                              _showError(e);
                            } finally {
                              if (context.mounted) {
                                setDialog(() => uploadingPdf = false);
                              }
                            }
                          },
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      uploadingPdf
                          ? 'Đang tải PDF...'
                          : 'Tải tệp đề PDF đính kèm mới',
                    ),
                  ),
                ] else
                  DropdownButtonFormField<String>(
                    initialValue: selectedTest,
                    decoration: const InputDecoration(labelText: 'Đề TOEIC'),
                    items: _assignableTests
                        .map(
                          (t) => DropdownMenuItem(
                            value: '${t['id']}',
                            child: Text('${t['titleTest'] ?? 'Đề thi'}'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => selectedTest = value,
                  ),
                DropdownButtonFormField<String>(
                  initialValue: latePolicy,
                  decoration: const InputDecoration(
                    labelText: 'Chính sách nộp trễ',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'ACCEPT_AND_MARK_LATE',
                      child: Text('Chấp nhận và đánh dấu trễ'),
                    ),
                    DropdownMenuItem(
                      value: 'REJECT_AFTER_DEADLINE',
                      child: Text('Từ chối sau hạn'),
                    ),
                  ],
                  onChanged: (value) =>
                      latePolicy = value ?? 'ACCEPT_AND_MARK_LATE',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: uploadingPdf ? null : () => Navigator.pop(context, true),
              child: const Text('Giao bài'),
            ),
          ],
        ),
      ),
    );

    final titleText = titleCtrl.text.trim();
    final instructionsText = instructionsCtrl.text.trim();
    titleCtrl.dispose();
    instructionsCtrl.dispose();

    if (ok != true) return;
    if (titleText.isEmpty) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Vui lòng nhập tên bài tập.',
          type: FeedbackType.warning,
        );
      }
      return;
    }
    if ((pdfMode && selectedMaterial == null) ||
        (!pdfMode && selectedTest == null)) {
      if (mounted) {
        AppFeedback.toast(
          context,
          pdfMode
              ? 'Vui lòng chọn hoặc tải lên một tệp PDF.'
              : 'Vui lòng chọn đề thi TOEIC để giao.',
          type: FeedbackType.warning,
        );
      }
      return;
    }

    try {
      await ref.read(classroomsRepositoryProvider).createAssignment(
        widget.classroomId,
        {
          'title': titleText,
          'instructions': instructionsText,
          'testId': pdfMode ? null : selectedTest,
          'materialId': pdfMode ? selectedMaterial : null,
          'deadline': deadline.toIso8601String().split('.').first,
          'latePolicy': latePolicy,
        },
      );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã giao bài tập và gửi thông báo tới lớp.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _openAssignment(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    if (!_isOwnerTeacher) {
      final isPdf = item['materialId'] != null && item['testId'] == null;
      if (isPdf) {
        await _openStudentPdfSheet(item);
      } else {
        final testId = item['testId']?.toString();
        if (testId != null && mounted) {
          context.push('/courses/$testId/take?assignmentId=$id');
        }
      }
      return;
    }

    await _openTeacherSubmissionsSheet(item);
  }

  Future<void> _openStudentPdfSheet(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    final materialId = item['materialId']?.toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${item['title'] ?? 'Bài tập PDF'}',
                style: Theme.of(sheetCtx).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Hạn nộp: ${DateTimeUtils.formatDateTime(item['deadline'])}',
                style: const TextStyle(color: EditorialColors.muted),
              ),
              if ((item['instructions'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('${item['instructions']}'),
              ],
              if (item['myLatestScore'] != null ||
                  (item['myTeacherComment'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  color: EditorialColors.accentSoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Điểm: ${item['myLatestScore'] ?? 'Chưa chấm'}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if ((item['myTeacherComment'] ?? '')
                          .toString()
                          .isNotEmpty)
                        Text('Nhận xét: ${item['myTeacherComment']}'),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (materialId != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _previewPdfPath(
                              '$_base/materials/$materialId/preview',
                              '${item['title'] ?? 'Đề bài PDF'}',
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Xem đề PDF'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => _downloadSignedUrl(
                            '$_base/materials/$materialId/download',
                          ),
                          icon: const Icon(Icons.download_outlined),
                          label: const Text('Tải đề PDF'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _submitPdfWork(id);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(
                    item['mySubmissionStatus'] == null ||
                            item['mySubmissionStatus'] == 'NOT_SUBMITTED'
                        ? 'Nộp bài PDF'
                        : 'Nộp lại bài PDF',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitPdfWork(String assignmentId) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (!mounted || result == null || result.files.single.bytes == null) return;
    final f = result.files.single;
    if (f.size > 10 * 1024 * 1024) {
      _showError(StateError('PDF không được vượt quá 10 MiB.'));
      return;
    }

    final noteCtrl = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nộp bài PDF'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Ghi chú (tùy chọn)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Nộp bài'),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (!mounted || submit != true) return;

    try {
      await ref.read(classroomsRepositoryProvider).submitPdfAssignment(
            assignmentId,
            bytes: f.bytes!,
            filename: f.name,
            note: note,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã nộp bài PDF thành công.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _openTeacherSubmissionsSheet(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    var sortBy = 'name';
    var direction = 'ASC';

    try {
      final repo = ref.read(classroomsRepositoryProvider);
      final results = await Future.wait([
        repo.getAssignmentSubmissions(
          id,
          sortBy: sortBy,
          direction: direction,
        ),
        repo.getAssignmentSummary(id),
      ]);
      var rows = ApiClient.listData(results[0]);
      final summary = results[1] as Map<String, dynamic>;
      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetCtx) => StatefulBuilder(
          builder: (sheetCtx, setSheet) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetCtx).height * .82,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Bài nộp: ${item['title'] ?? ''}',
                            style: Theme.of(sheetCtx).textTheme.titleLarge,
                          ),
                        ),
                        DropdownButton<String>(
                          value: '$sortBy:$direction',
                          items: const [
                            DropdownMenuItem(
                              value: 'name:ASC',
                              child: Text('Tên A–Z'),
                            ),
                            DropdownMenuItem(
                              value: 'name:DESC',
                              child: Text('Tên Z–A'),
                            ),
                            DropdownMenuItem(
                              value: 'score:DESC',
                              child: Text('Điểm cao'),
                            ),
                            DropdownMenuItem(
                              value: 'score:ASC',
                              child: Text('Điểm thấp'),
                            ),
                          ],
                          onChanged: (val) async {
                            if (val == null) return;
                            final parts = val.split(':');
                            sortBy = parts[0];
                            direction = parts[1];
                            final updated = ApiClient.listData(
                              await repo.getAssignmentSubmissions(
                                id,
                                sortBy: sortBy,
                                direction: direction,
                              ),
                            );
                            setSheet(() => rows = updated);
                          },
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      color: EditorialColors.secondary,
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Text('Sĩ số: ${summary['eligibleStudents'] ?? 0}'),
                          Text('Đã nộp: ${summary['submittedCount'] ?? 0}'),
                          Text('Nộp trễ: ${summary['lateCount'] ?? 0}'),
                          Text('Chưa nộp: ${summary['notSubmittedCount'] ?? 0}'),
                          Text('Đã nhận xét: ${summary['reviewedCount'] ?? 0}'),
                          if (summary['averageScore'] != null)
                            Text(
                              'Điểm TB: ${(summary['averageScore'] as num).toStringAsFixed(1)} (${summary['averageScoreSubmissionCount'] ?? 0} bài)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: EditorialColors.accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: rows.isEmpty
                        ? const EmptyView(message: 'Chưa có học viên/bài nộp.')
                        : ListView.builder(
                            itemCount: rows.length,
                            itemBuilder: (context, idx) {
                              final r = rows[idx];
                              final submissionId =
                                  (r['submissionId'] ?? r['id'] ?? '')
                                      .toString();
                              final isPdf =
                                  r['submissionId'] != null ||
                                  r['fileName'] != null;
                              final resultId = r['resultId']?.toString();

                              return ListTile(
                                title: Text(
                                  '${r['userName'] ?? r['studentName'] ?? 'Học viên'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${r['status'] ?? (r['isLate'] == true ? 'Nộp trễ' : 'Đã nộp')} · Điểm: ${r['score'] ?? 'Chưa chấm'}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isPdf && submissionId.isNotEmpty) ...[
                                      IconButton(
                                        tooltip: 'Xem trước PDF',
                                        onPressed: () => _previewPdfPath(
                                          '/classrooms/assignments/pdf-submissions/$submissionId/preview',
                                          '${r['fileName'] ?? 'Bài nộp PDF'}',
                                        ),
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Tải bài PDF',
                                        onPressed: () => _downloadSignedUrl(
                                          '/classrooms/assignments/pdf-submissions/$submissionId/download',
                                        ),
                                        icon: const Icon(
                                          Icons.download_outlined,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Chấm điểm & nhận xét',
                                        onPressed: () =>
                                            _gradePdf(r, submissionId),
                                        icon: const Icon(Icons.edit_note),
                                      ),
                                    ] else if (resultId != null) ...[
                                      IconButton(
                                        tooltip: 'Xem bài làm TOEIC',
                                        onPressed: () {
                                          Navigator.pop(sheetCtx);
                                          context.push(
                                            '/results/$resultId?assignmentView=true',
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Nhận xét',
                                        onPressed: () => _feedbackExam(r),
                                        icon: const Icon(
                                          Icons.comment_outlined,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _editAssignment(Map<String, dynamic> assignment) async {
    final titleCtrl = TextEditingController(text: '${assignment['title'] ?? ''}');
    final instructionsCtrl = TextEditingController(
      text: '${assignment['instructions'] ?? ''}',
    );
    final id = '${assignment['id']}';
    var latePolicy = '${assignment['latePolicy'] ?? 'ACCEPT_AND_MARK_LATE'}';
    var deadline =
        DateTimeUtils.parseVietnamDateTime(assignment['deadline']) ??
        DateTimeUtils.nowInVietnam().add(const Duration(days: 7));

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Sửa bài tập / gia hạn'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Tên bài'),
              ),
              TextField(
                controller: instructionsCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Hướng dẫn'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final now = DateTimeUtils.nowInVietnam();
                  // Đảm bảo firstDate luôn <= initialDate để tránh crash khi hạn cũ nằm trong quá khứ.
                  final earliest = deadline.isBefore(now)
                      ? deadline.subtract(const Duration(days: 1))
                      : now.subtract(const Duration(days: 1));
                  final selectedDate = await showDatePicker(
                    context: context,
                    initialDate: deadline,
                    firstDate: earliest,
                    lastDate: now.add(const Duration(days: 730)),
                  );
                  if (selectedDate == null || !context.mounted) return;
                  final selectedTime = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(deadline),
                  );
                  setDialog(
                    () => deadline = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime?.hour ?? deadline.hour,
                      selectedTime?.minute ?? deadline.minute,
                    ),
                  );
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  'Hạn nộp: ${DateTimeUtils.formatDateTime(deadline)}',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: latePolicy,
                decoration: const InputDecoration(
                  labelText: 'Chính sách nộp trễ',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ACCEPT_AND_MARK_LATE',
                    child: Text('Chấp nhận và đánh dấu trễ'),
                  ),
                  DropdownMenuItem(
                    value: 'REJECT_AFTER_DEADLINE',
                    child: Text('Từ chối sau hạn'),
                  ),
                ],
                onChanged: (value) => latePolicy = value ?? latePolicy,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    final newTitle = titleCtrl.text.trim();
    final newInst = instructionsCtrl.text.trim();
    titleCtrl.dispose();
    instructionsCtrl.dispose();

    if (ok != true) return;
    try {
      await ref.read(classroomsRepositoryProvider).updateAssignment(id, {
        'title': newTitle,
        'instructions': newInst,
        'deadline': deadline.toIso8601String().split('.').first,
        'latePolicy': latePolicy,
      });
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã cập nhật bài tập và gửi thông báo.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteAssignment(Map<String, dynamic> assignment) async {
    final id = '${assignment['id']}';
    final confirm = await AppFeedback.confirm(
      context,
      title: 'Xóa bài tập?',
      message: 'Thao tác này sẽ xóa vĩnh viễn bài tập và các tệp PDF nộp kèm.',
      confirmLabel: 'Xóa',
      destructive: true,
    );
    if (confirm != true) return;
    try {
      await ref.read(classroomsRepositoryProvider).deleteAssignment(id);
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã xóa bài tập.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _feedbackExam(Map<String, dynamic> row) async {
    final commentCtrl = TextEditingController(
      text: '${row['teacherComment'] ?? ''}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nhận xét bài làm'),
        content: TextField(
          controller: commentCtrl,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Nhận xét'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    final commentText = commentCtrl.text.trim();
    commentCtrl.dispose();

    if (ok != true) return;
    try {
      await ref
          .read(classroomsRepositoryProvider)
          .saveExamSubmissionFeedback('${row['resultId']}', commentText);
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã lưu nhận xét.',
          type: FeedbackType.success,
        );
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _gradePdf(Map<String, dynamic> row, String submissionId) async {
    final scoreCtrl = TextEditingController(text: '${row['score'] ?? ''}');
    final commentCtrl = TextEditingController(
      text: '${row['teacherComment'] ?? ''}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chấm bài PDF'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: scoreCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Điểm (0–990, tùy chọn)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: commentCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Nhận xét'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    final rawScore = scoreCtrl.text.trim();
    final commentText = commentCtrl.text.trim();
    scoreCtrl.dispose();
    commentCtrl.dispose();

    if (ok != true) return;
    int? parsedScore;
    if (rawScore.isNotEmpty) {
      parsedScore = int.tryParse(rawScore);
      if (parsedScore == null || parsedScore < 0 || parsedScore > 990) {
        if (mounted) {
          AppFeedback.toast(
            context,
            'Điểm phải nằm trong khoảng 0–990.',
            type: FeedbackType.warning,
          );
        }
        return;
      }
    }

    try {
      await ref.read(classroomsRepositoryProvider).savePdfSubmissionFeedback(
            submissionId,
            score: parsedScore,
            comment: commentText,
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã lưu điểm và nhận xét bài PDF.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }
}
