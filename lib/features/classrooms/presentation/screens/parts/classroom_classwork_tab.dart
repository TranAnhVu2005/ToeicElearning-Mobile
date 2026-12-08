part of '../classroom_detail_screen.dart';

/// Tab **Bài tập (`Classwork`)**: quản lý tài liệu PDF (xem trước/tải/xóa),
/// đề thi riêng của lớp và danh sách bài tập TOEIC / PDF.
extension _ClassroomClassworkTab on _ClassroomDetailScreenState {
  Widget _classworkTab() {
    final usedBytes = _materials.fold<int>(
      0,
      (sum, item) => sum + ((item['sizeBytes'] as num?)?.toInt() ?? 0),
    );

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Tài liệu học tập (PDF)',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              if (_isOwnerTeacher)
                IconButton(
                  onPressed: _uploadMaterial,
                  icon: const Icon(Icons.upload_file),
                  tooltip: 'Tải PDF lên',
                ),
            ],
          ),
          if (_materials.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Đã dùng ${(usedBytes / (1024 * 1024)).toStringAsFixed(1)} / 512 MiB',
                style: const TextStyle(
                  fontSize: 13,
                  color: EditorialColors.muted,
                ),
              ),
            ),
          if (_materials.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Chưa có tài liệu học tập nào.',
                style: TextStyle(color: EditorialColors.muted),
              ),
            ),
          for (final m in _materials)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
                side: const BorderSide(color: EditorialColors.lineLight),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: EditorialColors.danger,
                ),
                title: Text('${m['title'] ?? 'Tài liệu PDF'}'),
                subtitle: Text(
                  '${(((m['sizeBytes'] as num?)?.toInt() ?? 0) / 1024).toStringAsFixed(0)} KB · ${DateTimeUtils.formatDateTime(m['createdAt'])}',
                ),
                onTap: () => _previewPdfPath(
                  '$_base/materials/${m['id']}/preview',
                  '${m['title'] ?? 'Tài liệu'}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'preview') {
                      await _previewPdfPath(
                        '$_base/materials/${m['id']}/preview',
                        '${m['title'] ?? 'Tài liệu'}',
                      );
                    } else if (action == 'download') {
                      await _downloadSignedUrl(
                        '$_base/materials/${m['id']}/download',
                      );
                    } else if (action == 'delete') {
                      final confirm = await AppFeedback.confirm(
                        context,
                        title: 'Xóa tài liệu?',
                        message:
                            'Tài liệu và tệp PDF trên hệ thống sẽ bị xóa vĩnh viễn.',
                        confirmLabel: 'Xóa',
                        destructive: true,
                      );
                      if (confirm == true && mounted) {
                        try {
                          await ref
                              .read(classroomsRepositoryProvider)
                              .deleteMaterial(widget.classroomId, '${m['id']}');
                          await _load();
                        } catch (e) {
                          _showError(e);
                        }
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'preview',
                      child: Text('Xem trước PDF'),
                    ),
                    const PopupMenuItem(
                      value: 'download',
                      child: Text('Tải về'),
                    ),
                    if (_isOwnerTeacher)
                      const PopupMenuItem(value: 'delete', child: Text('Xóa')),
                  ],
                ),
              ),
            ),
          const Divider(height: 32),
          const Text(
            'Bài tập',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (_isOwnerTeacher) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () =>
                    context.push('/classrooms/${widget.classroomId}/tests'),
                icon: const Icon(Icons.edit_note),
                label: const Text('Quản lý đề riêng lớp'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (_assignments.isEmpty)
            const EmptyView(message: 'Chưa có bài tập nào.')
          else
            for (final a in _assignments)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                  side: const BorderSide(color: EditorialColors.lineLight),
                ),
                child: ListTile(
                  leading: Icon(
                    a['materialId'] != null && a['testId'] == null
                        ? Icons.upload_file_outlined
                        : Icons.assignment_outlined,
                    color: EditorialColors.accent,
                  ),
                  title: Text(
                    '${a['title'] ?? 'Bài tập'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${(a['instructions'] ?? '').toString().isEmpty ? '' : '${a['instructions']}\n'}Hạn nộp: ${DateTimeUtils.formatDateTime(a['deadline'])}',
                  ),
                  isThreeLine: true,
                  onTap: () => _openAssignment(a),
                  trailing: _isOwnerTeacher
                      ? PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') _editAssignment(a);
                            if (value == 'delete') _deleteAssignment(a);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Sửa / gia hạn'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Xóa bài tập'),
                            ),
                          ],
                        )
                      : const Icon(Icons.chevron_right),
                ),
              ),
        ],
      ),
    );
  }
}
