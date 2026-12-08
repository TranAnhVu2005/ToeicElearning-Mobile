part of '../classroom_detail_screen.dart';

/// Tab **Mọi người (`People`)**: hiển thị giáo viên chủ nhiệm, tài khoản hiện tại
/// và danh sách lọc/duyệt/chặn/xóa thành viên dành cho giáo viên.
extension _ClassroomPeopleTab on _ClassroomDetailScreenState {
  Widget _peopleTab() {
    final currentUser = ref.watch(authControllerProvider).valueOrNull;
    final teacherName = (_cls['teacherName'] ?? '').toString().trim();

    return RefreshIndicator(
      onRefresh: _isOwnerTeacher ? _reloadMembers : _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          if (!_isOwnerTeacher) ...[
            if (teacherName.isNotEmpty)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                  side: const BorderSide(color: EditorialColors.lineLight),
                ),
                child: ListTile(
                  leading: const Icon(
                    Icons.school_outlined,
                    color: EditorialColors.accent,
                  ),
                  title: Text(
                    teacherName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Giáo viên chủ nhiệm lớp'),
                ),
              ),
            if (currentUser != null)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                  side: const BorderSide(color: EditorialColors.lineLight),
                ),
                child: ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(
                    '${currentUser['userName'] ?? 'Bạn'} (Bạn)',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${currentUser['userEmail'] ?? ''}'),
                ),
              ),
          ],
          if (_isOwnerTeacher) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final st in const [
                    ('ALL', 'Tất cả'),
                    ('PENDING', 'Chờ duyệt'),
                    ('APPROVED', 'Đã duyệt'),
                    ('BLOCKED', 'Đã chặn'),
                    ('REMOVED', 'Đã xóa'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(st.$2),
                        selected: _memberFilter == st.$1,
                        onSelected: (_) {
                          _refresh(() => _memberFilter = st.$1);
                          _reloadMembers();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_members.isEmpty)
              const EmptyView(message: 'Chưa có thành viên phù hợp.')
            else
              for (final member in _members)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                    side: const BorderSide(color: EditorialColors.lineLight),
                  ),
                  child: ListTile(
                    title: Text(
                      '${member['userName'] ?? 'Học viên'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${member['userEmail'] ?? ''}\nTrạng thái: ${member['status'] ?? ''}',
                    ),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) => _memberStatus(member, value),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'APPROVED',
                          child: Text('Duyệt'),
                        ),
                        PopupMenuItem(value: 'BLOCKED', child: Text('Chặn')),
                        PopupMenuItem(value: 'REMOVED', child: Text('Xóa')),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
