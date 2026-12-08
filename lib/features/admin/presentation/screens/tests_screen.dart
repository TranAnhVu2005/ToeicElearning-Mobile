import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../admin_shared.dart';

/// Màn hình Quản lý Đề thi hệ thống (Admin):
/// - Tìm kiếm, lọc `ALL`/`PUBLISHED`/`DRAFT`, sắp xếp và phân trang.
/// - Mở trình soạn đề toàn màn hình, sửa nhanh metadata/ảnh bìa/VIP (`1–99,999,999 đ`),
///   xuất bản/nháp và xóa đề (`ARCHIVED` nếu đã có lịch sử, `DELETED` nếu chưa).
class AdminTestsScreen extends ConsumerStatefulWidget {
  const AdminTestsScreen({super.key});

  @override
  ConsumerState<AdminTestsScreen> createState() => _AdminTestsScreenState();
}

class _AdminTestsScreenState extends AdminScreenState<AdminTestsScreen> {
  final _search = TextEditingController();
  String _sortBy = 'createdAt';
  String _direction = 'DESC';

  @override
  String get title => 'Quản lý đề thi';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Future<void> load() => loadSafely(() async {
    final response = await ref
        .read(apiClientProvider)
        .get(
          '/exam/admin/list',
          query: {
            'numberPage': page,
            'sizeOfPage': 20,
            'keyWord': keyword,
            'status': filter == 'ALL' ? null : filter,
            'sortBy': _sortBy,
            'direction': _direction,
          },
        );
    applyPage(response);
  });

  Future<void> _editMetadata(Map<String, dynamic> row) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    final titleCtrl = TextEditingController(text: '${row['titleTest'] ?? ''}');
    final coverCtrl = TextEditingController(
      text: '${row['coverImageUrl'] ?? ''}',
    );
    final priceCtrl = TextEditingController(
      text: '${row['vipPriceVnd'] ?? ''}',
    );
    var isVip = row['isVip'] == true;
    var uploadingCover = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Sửa thông tin & VIP đề thi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Tên đề'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: coverCtrl,
                  decoration: const InputDecoration(labelText: 'Ảnh bìa URL'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: uploadingCover
                        ? null
                        : () async {
                            final picked = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                            );
                            if (picked == null) return;
                            setDialogState(() => uploadingCover = true);
                            try {
                              final uploaded = ApiClient.mapData(
                                await ref.read(apiClientProvider).upload(
                                  '/media/upload',
                                  {
                                    'file': await MultipartFile.fromFile(
                                      picked.path,
                                      filename: picked.name,
                                    ),
                                    'folder': 'exams/$id/covers',
                                    'privateExamMedia': false,
                                  },
                                ),
                              );
                              coverCtrl.text = (uploaded['url'] ?? '')
                                  .toString();
                            } catch (e) {
                              if (context.mounted) {
                                AppFeedback.toast(
                                  context,
                                  parseApiError(e),
                                  type: FeedbackType.error,
                                );
                              }
                            } finally {
                              if (context.mounted) {
                                setDialogState(() => uploadingCover = false);
                              }
                            }
                          },
                    icon: const Icon(Icons.upload_outlined),
                    label: Text(
                      uploadingCover ? 'Đang tải ảnh...' : 'Tải ảnh bìa lên',
                    ),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Đề VIP'),
                  value: isVip,
                  onChanged: (value) => setDialogState(() => isVip = value),
                ),
                if (isVip)
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Giá VIP (1 – 99.999.999 VND)',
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
              onPressed: uploadingCover
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    final nextTitle = titleCtrl.text.trim();
    final nextCover = coverCtrl.text.trim();
    final parsedPrice = int.tryParse(priceCtrl.text.trim());
    titleCtrl.dispose();
    coverCtrl.dispose();
    priceCtrl.dispose();

    if (!mounted || saved != true) return;
    if (nextTitle.isEmpty) {
      AppFeedback.toast(
        context,
        'Tên đề thi không được để trống.',
        type: FeedbackType.warning,
      );
      return;
    }
    if (isVip &&
        (parsedPrice == null || parsedPrice < 1 || parsedPrice > 99999999)) {
      AppFeedback.toast(
        context,
        'Giá đề VIP phải từ 1 đến 99.999.999 VND.',
        type: FeedbackType.warning,
      );
      return;
    }

    await runAction(
      () => ref
          .read(apiClientProvider)
          .patch(
            '/exam/update/$id/metadata',
            data: {
              'titleTest': nextTitle,
              'coverImageUrl': nextCover.isEmpty ? null : nextCover,
              'clearCoverImage': nextCover.isEmpty,
              'status': row['status'],
              'isVip': isVip,
              'vipPriceVnd': isVip ? parsedPrice : null,
            },
          ),
      success: 'Đã cập nhật thông tin đề thi.',
    );
  }

  Future<void> _setStatus(
    Map<String, dynamic> row, {
    required bool publish,
  }) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    await runAction(
      () => ref
          .read(apiClientProvider)
          .patch('/exam/$id/${publish ? 'publish' : 'draft'}'),
      success: publish ? 'Đã xuất bản đề thi.' : 'Đã chuyển đề về bản nháp.',
    );
  }

  Future<void> _deleteOrArchive(Map<String, dynamic> row) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Xóa đề thi?',
      message:
          'Hệ thống sẽ lưu trữ về Bản nháp (ARCHIVED) nếu đề đã có lượt thi/giao dịch, hoặc xóa vĩnh viễn (DELETED) nếu chưa có tham chiếu.',
      confirmLabel: 'Xác nhận xóa',
      destructive: true,
    );
    if (confirmed != true) return;

    try {
      final res = await ref.read(apiClientProvider).delete('/exam/delete/$id');
      final outcome = (res is Map ? res['data'] : res)?.toString() ?? '';
      if (mounted) {
        AppFeedback.toast(
          context,
          outcome == 'ARCHIVED'
              ? 'Đề đã có lịch sử tham chiếu nên được chuyển về Bản nháp (ARCHIVED).'
              : 'Đã xóa vĩnh viễn đề thi.',
          type: FeedbackType.success,
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    SizedBox(
      height: 48,
      child: FilledButton.icon(
        onPressed: () async {
          final changed = await context.push<bool>('/admin/tests/new');
          if (changed == true) load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Thêm đề mới'),
      ),
    ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _search,
            onSubmitted: (_) {
              keyword = _search.text.trim();
              page = 1;
              load();
            },
            decoration: const InputDecoration(labelText: 'Tìm đề thi'),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () {
              keyword = _search.text.trim();
              page = 1;
              load();
            },
            child: const Text('Tìm'),
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: filter,
            decoration: const InputDecoration(
              labelText: 'Trạng thái',
              isDense: true,
            ),
            items: const ['ALL', 'PUBLISHED', 'DRAFT']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) {
              filter = value ?? 'ALL';
              page = 1;
              load();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: '$_sortBy:$_direction',
            decoration: const InputDecoration(
              labelText: 'Sắp xếp',
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(value: 'createdAt:DESC', child: Text('Mới nhất')),
              DropdownMenuItem(value: 'createdAt:ASC', child: Text('Cũ nhất')),
              DropdownMenuItem(value: 'titleTest:ASC', child: Text('Tên A - Z')),
            ],
            onChanged: (value) {
              if (value == null) return;
              final parts = value.split(':');
              _sortBy = parts[0];
              _direction = parts[1];
              page = 1;
              load();
            },
          ),
        ),
      ],
    ),
    const SizedBox(height: 12),
    for (final row in rows)
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: const BorderSide(color: EditorialColors.lineLight),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                title: Text(
                  '${row['titleTest'] ?? 'Đề thi'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${row['status'] ?? ''} · ${row['isVip'] == true ? 'VIP (${DateTimeUtils.formatVnd(row['vipPriceVnd'])})' : 'Miễn phí'}',
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () async {
                      final changed = await context.push<bool>(
                        '/admin/tests/${adminId(row)}/edit',
                      );
                      if (changed == true) load();
                    },
                    child: const Text('Sửa nội dung đề'),
                  ),
                  TextButton(
                    onPressed: () => _editMetadata(row),
                    child: const Text('Sửa metadata'),
                  ),
                  if (row['status'] == 'DRAFT')
                    TextButton(
                      onPressed: () => _setStatus(row, publish: true),
                      child: const Text('Xuất bản'),
                    ),
                  if (row['status'] == 'PUBLISHED')
                    TextButton(
                      onPressed: () => _setStatus(row, publish: false),
                      child: const Text('Chuyển nháp'),
                    ),
                  TextButton(
                    onPressed: () => _deleteOrArchive(row),
                    child: const Text('Xóa'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
  ];
}
