import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/widgets/editorial_brand_app_bar.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/courses_repository.dart';

/// Màn hình Thư viện đề thi TOEIC: hỗ trợ tìm kiếm từ khóa, lọc theo cấu trúc
/// (`ALL`/`FULL`/`LISTENING`/`READING`), gói đề (`Tất cả`/`Miễn phí`/`VIP`), sắp xếp và phân trang 10 đề/trang.
class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key, this.initialCategory, this.initialIsVip});

  final String? initialCategory;
  final bool? initialIsVip;

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  Object? _error;
  late String _category;
  bool? _isVip;
  String _sortBy = 'createdAt';
  String _direction = 'DESC';
  final _search = TextEditingController();
  int _page = 1;
  int _totalPages = 1;
  int _totalElements = 0;

  @override
  void initState() {
    super.initState();
    const validCategories = {'ALL', 'FULL', 'LISTENING', 'READING'};
    final initial = (widget.initialCategory ?? 'ALL').toUpperCase();
    _category = validCategories.contains(initial) ? initial : 'ALL';
    _isVip = widget.initialIsVip;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ApiPage result = await ref
          .read(coursesRepositoryProvider)
          .catalog(
            page: _page,
            size: 10,
            category: _category,
            isVip: _isVip,
            keyword: _search.text.trim(),
            sortBy: _sortBy,
            direction: _direction,
          );
      _items = result.content;
      _page = result.pageNumber;
      _totalPages = result.totalPages;
      _totalElements = result.totalElements;
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _category = 'ALL';
      _isVip = null;
      _sortBy = 'createdAt';
      _direction = 'DESC';
      _page = 1;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final isAdmin = RoleUtils.isAdmin(user);
    final streak = user == null
        ? null
        : (user['currentStreak'] as num?)?.toInt() ?? 0;

    return Scaffold(
      appBar: EditorialBrandAppBar(
        showBrandTitle: true,
        streakDays: streak,
        onStreakTap: () => context.go('/profile'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 92),
            children: [
            SizedBox(
              height: 148,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    AppAssets.coursesLibrary,
                    fit: BoxFit.cover,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: .52),
                          Colors.white.withValues(alpha: .94),
                        ],
                      ),
                    ),
                  ),
                  const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: 'Thư viện đề thi ',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.primary,
                          ),
                          children: [
                            TextSpan(
                              text: 'TOEIC',
                              style: TextStyle(
                                color: EditorialColors.accent,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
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
            if (isAdmin)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: () => context.push('/admin/tests/new'),
                          icon: const Icon(Icons.add),
                          label: const Text('Soạn đề mới'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/admin/tests'),
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Quản trị đề'),
                        ),
                      ),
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
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_search.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Xóa từ khóa',
                          onPressed: () {
                            _search.clear();
                            setState(() => _page = 1);
                            _load();
                          },
                          icon: const Icon(Icons.clear),
                        ),
                      IconButton(
                        tooltip: 'Tìm kiếm',
                        onPressed: () {
                          setState(() => _page = 1);
                          _load();
                        },
                        icon: const Icon(Icons.arrow_forward),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Bộ lọc cấu trúc đề thi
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
                    ('ALL', 'Tất cả cấu trúc'),
                    ('FULL', 'Full Test (200 câu)'),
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
            // Bộ lọc gói đề (Miễn phí / VIP) và sắp xếp
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<bool?>(
                      initialValue: _isVip,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Gói đề',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Tất cả')),
                        DropdownMenuItem(value: false, child: Text('Miễn phí')),
                        DropdownMenuItem(value: true, child: Text('Đề VIP')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _isVip = value;
                          _page = 1;
                        });
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: '$_sortBy:$_direction',
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Sắp xếp',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'createdAt:DESC',
                          child: Text('Mới nhất'),
                        ),
                        DropdownMenuItem(
                          value: 'createdAt:ASC',
                          child: Text('Cũ nhất'),
                        ),
                        DropdownMenuItem(
                          value: 'titleTest:ASC',
                          child: Text('Tên A - Z'),
                        ),
                        DropdownMenuItem(
                          value: 'titleTest:DESC',
                          child: Text('Tên Z - A'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        final parts = value.split(':');
                        setState(() {
                          _sortBy = parts[0];
                          _direction = parts[1];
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
                  message: parseApiError(
                    _error!,
                    fallback: 'Không tải được danh sách đề thi.',
                  ),
                  onRetry: _load,
                ),
              )
            else if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    const EmptyView(message: 'Không tìm thấy đề thi phù hợp.'),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _resetFilters,
                        child: const Text('Đặt lại bộ lọc'),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: EditorialColors.surface,
                    border: Border.all(color: EditorialColors.lineLight),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Row(
                    children: [
                      Image.asset(
                        AppAssets.tobyStudyingBook,
                        width: 36,
                        height: 36,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Chọn đề nào hôm nay? Bạn có thể luyện từng Part hoặc làm Full Test 120 phút.',
                          style: TextStyle(
                            fontSize: 13,
                            color: EditorialColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tìm thấy $_totalElements bộ đề thi',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: EditorialColors.muted,
                      ),
                    ),
                    if (_category != 'ALL' ||
                        _isVip != null ||
                        _search.text.isNotEmpty)
                      TextButton(
                        onPressed: _resetFilters,
                        child: const Text('Đặt lại'),
                      ),
                  ],
                ),
              ),
              for (final item in _items) _ExamCard(item: item),
              if (_totalPages > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: _page <= 1 || _loading
                              ? null
                              : () {
                                  setState(() => _page--);
                                  _load();
                                },
                          child: const Text('Trước'),
                        ),
                      ),
                      Text('Trang $_page / $_totalPages'),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: _page >= _totalPages || _loading
                              ? null
                              : () {
                                  setState(() => _page++);
                                  _load();
                                },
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
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final title = (item['titleTest'] ?? 'Đề thi TOEIC').toString();
    final cover = (item['coverImageUrl'] ?? '').toString().trim();
    final vip = item['isVip'] == true;
    final price = item['vipPriceVnd'] != null
        ? DateTimeUtils.formatVnd(item['vipPriceVnd'])
        : '';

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
              child: cover.isEmpty
                  ? Image.asset(
                      AppAssets.coursesBookBg,
                      fit: BoxFit.cover,
                    )
                  : Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Image.asset(
                        AppAssets.coursesBookBg,
                        fit: BoxFit.cover,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Đề TOEIC  ·  ${item['durationMinutes'] ?? 120} phút',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorialColors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                  const SizedBox(height: 6),
                  Text(
                    vip ? 'VIP${price.isEmpty ? '' : ' · $price'}' : 'MIỄN PHÍ',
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
                    height: 48,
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
