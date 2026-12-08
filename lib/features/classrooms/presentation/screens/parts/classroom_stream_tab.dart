part of '../classroom_detail_screen.dart';

/// Tab **Bảng tin (`Stream`)**: banner chủ đề lớp học, mã lớp, nút tùy chỉnh giao diện
/// và form đăng thông báo gửi Gmail + Hộp thư Thông báo trong app.
extension _ClassroomStreamTab on _ClassroomDetailScreenState {
  Widget _streamTab(Map<String, dynamic> cls) {
    final themeColor = parseClassroomThemeColor(cls['themeColor']?.toString());
    final joinCode = (cls['joinCode'] ?? '—').toString();
    final desc = (cls['description'] ?? '').toString().trim();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              image: DecorationImage(
                image: resolveClassroomBannerImage(
                  cls['bannerUrl']?.toString(),
                ),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  themeColor.withValues(alpha: .72),
                  BlendMode.srcOver,
                ),
              ),
              border: Border.all(color: themeColor, width: 1.5),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cls['className'] ?? 'Lớp học'}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    desc,
                    style: const TextStyle(height: 1.4, color: Colors.white),
                  ),
                ],
                if (_isOwnerTeacher || joinCode != '—') ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        'Mã lớp: $joinCode',
                        style: EditorialTypography.technical(
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
                      if (joinCode != '—')
                        IconButton(
                          tooltip: 'Sao chép mã lớp',
                          color: Colors.white,
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: joinCode),
                            );
                            if (mounted) {
                              AppFeedback.toast(
                                context,
                                'Đã sao chép mã lớp.',
                                type: FeedbackType.success,
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_outlined, size: 18),
                        ),
                    ],
                  ),
                ],
                if (_isOwnerTeacher)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _editClass(cls),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Chỉnh sửa lớp'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _changeAppearance(cls),
                        icon: const Icon(Icons.palette_outlined, size: 18),
                        label: const Text('Giao diện'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(classroomsRepositoryProvider)
                                .rotateJoinCode(widget.classroomId);
                            if (mounted) {
                              AppFeedback.toast(
                                context,
                                'Đã tạo mã lớp mới.',
                                type: FeedbackType.success,
                              );
                            }
                            await _load();
                          } catch (error) {
                            _showError(error);
                          }
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Đổi mã lớp'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (_isOwnerTeacher) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _inviteMembers,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Mời học viên qua Gmail'),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Đăng thông báo bảng tin',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Tiêu đề thông báo',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _content,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Nội dung'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _announce,
                child: const Text('Đăng thông báo'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: EditorialColors.surface,
              border: Border.all(color: EditorialColors.lineLight),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              children: [
                Image.asset(
                  AppAssets.tobyStudyingBook,
                  width: 58,
                  height: 58,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đây là nơi bạn giao tiếp với lớp học của mình',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: EditorialColors.primary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Thông báo bảng tin được gửi trực tiếp qua Hộp thư Thông báo trong app và Gmail của học viên.',
                        style: TextStyle(
                          fontSize: 13,
                          color: EditorialColors.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
