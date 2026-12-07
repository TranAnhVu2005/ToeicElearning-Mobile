import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  Object? _error;
  String _category = 'ALL';
  final _search = TextEditingController();
  int _page = 1;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).examCatalog(
        page: _page,
        size: 10,
        category: _category,
        keyword: _search.text.trim(),
      );
      _items = (result['content'] as List? ?? const [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      _page = (result['pageNumber'] as num?)?.toInt() ?? _page;
      _totalPages = (result['totalPages'] as num?)?.toInt() ?? 1;
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thư viện đề thi TOEIC')),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            SizedBox(
              height: 148,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/courses/courses_library.jpg',
                    fit: BoxFit.cover,
                  ),
                  ColoredBox(color: Colors.white.withValues(alpha: .58)),
                  const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Thư viện đề thi TOEIC',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: EditorialColors.primary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Khám phá và chọn đề thi phù hợp.',
                        style: TextStyle(color: EditorialColors.text),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  setState(() => _page = 1);
                  _load();
                },
                decoration: InputDecoration(
                  hintText: 'Tìm kiếm theo tên đề thi...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Tìm kiếm',
                    onPressed: _load,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 52,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final entry in const [
                    ('ALL', 'Tất cả'),
                    ('FULL', 'Full Test'),
                    ('LISTENING', 'Listening'),
                    ('READING', 'Reading'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.$2),
                        selected: _category == entry.$1,
                        onSelected: (_) {
                          setState(() {
                            _category = entry.$1;
                            _page = 1;
                          });
                          _load();
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (_loading)
              const SizedBox(
                height: 240,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SizedBox(
                height: 240,
                child: ErrorView(
                  message: 'Không tải được danh sách đề thi. Kiểm tra kết nối backend rồi thử lại.',
                  onRetry: _load,
                ),
              )
            else if (_items.isEmpty)
              const SizedBox(
                height: 240,
                child: EmptyView(message: 'Không tìm thấy đề thi phù hợp.'),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(
                  'Tìm thấy ${_items.length} bộ đề thi',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: EditorialColors.muted,
                  ),
                ),
              ),
              for (final item in _items) _ExamCard(item: item),
              if (_totalPages > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: _page <= 1 || _loading
                              ? null
                              : () { setState(() => _page--); _load(); },
                          child: const Text('Trước'),
                        ),
                      ),
                      Text('Trang $_page / $_totalPages'),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: _page >= _totalPages || _loading
                              ? null
                              : () { setState(() => _page++); _load(); },
                          child: const Text('Tiếp'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final title = (item['titleTest'] ?? 'Đề thi TOEIC').toString();
    final cover = item['coverImageUrl'] as String?;
    final vip = item['isVip'] == true;
    final price = item['vipPriceVnd'];
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      color: EditorialColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: EditorialColors.lineLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 76,
              height: 104,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(color: EditorialColors.secondary),
              child: cover == null || cover.isEmpty
                  ? const Center(
                      child: Text(
                        'Chưa có ảnh',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: EditorialColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text(
                          'Chưa có ảnh',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: EditorialColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '▱ Đề TOEIC  ·  ${item['durationMinutes'] ?? 120} phút',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorialColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: EditorialColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vip
                        ? 'VIP${price == null ? '' : ' · $price đ'}'
                        : 'MIỄN PHÍ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: vip
                          ? EditorialColors.accent
                          : EditorialColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Luyện Part hoặc Full Test',
                    style: TextStyle(
                      fontSize: 13,
                      color: EditorialColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                      child: FilledButton(
                        onPressed: () => context.push('/courses/${item['id']}'),
                      child: const Text('Chi tiết đề  ›'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
