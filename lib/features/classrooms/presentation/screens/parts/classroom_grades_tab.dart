part of '../classroom_detail_screen.dart';

/// Tab **Điểm số (`Grades`)**: tổng hợp điểm trung bình (học viên) và danh sách
/// điểm/trạng thái từng bài tập để mở nhanh chi tiết chấm bài.
extension _ClassroomGradesTab on _ClassroomDetailScreenState {
  Widget _gradesTab() {
    final scoredAssignments = _assignments
        .where((a) => a['myLatestScore'] != null || a['score'] != null)
        .toList();
    final avg = scoredAssignments.isEmpty
        ? null
        : scoredAssignments.fold<double>(
                0,
                (sum, a) =>
                    sum +
                    ((a['myLatestScore'] ?? a['score']) as num).toDouble(),
              ) /
              scoredAssignments.length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          if (!_isOwnerTeacher && avg != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: EditorialColors.accentSoft,
                border: Border.all(color: EditorialColors.accent),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Điểm trung bình của bạn',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    avg.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: EditorialColors.accent,
                      fontFeatures: EditorialTypography.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          if (_assignments.isEmpty)
            const EmptyView(message: 'Chưa có bài tập để hiển thị điểm.')
          else
            for (final assignment in _assignments)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                  side: const BorderSide(color: EditorialColors.lineLight),
                ),
                child: ListTile(
                  title: Text(
                    '${assignment['title'] ?? 'Bài tập'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Trạng thái: ${assignment['mySubmissionStatus'] ?? assignment['submissionStatus'] ?? assignment['status'] ?? '—'} · Điểm: ${assignment['myLatestScore'] ?? assignment['score'] ?? '—'}\n'
                    '${(assignment['myTeacherComment'] ?? assignment['teacherComment'] ?? '').toString()}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openAssignment(assignment),
                ),
              ),
        ],
      ),
    );
  }
}
