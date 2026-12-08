import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../courses/data/courses_repository.dart';

/// Màn hình Trang chủ Editorial: Hero slideshow 4 ảnh, lộ trình học 3 bước,
/// danh sách đề thi nổi bật (tối đa 2 đề) và bảng tổng quan cấu trúc 7 Parts TOEIC.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _slides = [
    ('assets/images/home/background_sach.jpg', 'English', 'is life'),
    ('assets/images/home/bangtrang.jpg', 'Learn', 'with purpose'),
    ('assets/images/home/cacChuCai.jpg', 'Practice', 'every day'),
    ('assets/images/home/toeic_980_co_ban_tay.jpg', 'Reach', 'your next score'),
  ];
  final _controller = PageController();
  Timer? _timer;
  int _slide = 0;
  bool _playing = true;
  bool _loading = true;
  Object? _error;
  List<Map<String, dynamic>> _featured = [];

  @override
  void initState() {
    super.initState();
    _loadFeatured();
  }

  void _syncTimer() {
    _timer?.cancel();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_playing && !reduced) {
      _timer = Timer.periodic(const Duration(seconds: 6), (_) => _next());
    }
  }

  void _next() {
    if (!mounted) return;
    final next = (_slide + 1) % _slides.length;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(next);
    } else {
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
    setState(() => _slide = next);
  }

  void _previous() {
    final previous = (_slide - 1 + _slides.length) % _slides.length;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(previous);
    } else {
      _controller.animateToPage(
        previous,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
    setState(() => _slide = previous);
  }

  Future<void> _loadFeatured() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _featured = await ref.read(coursesRepositoryProvider).featured(size: 2);
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadFeatured,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _hero(context),
            _learningPath(context),
            _featuredSection(context),
            _parts(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );

  Widget _hero(BuildContext context) => SizedBox(
    height: math.min(
      math.max(MediaQuery.sizeOf(context).height * .58, 500),
      560,
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          onPageChanged: (index) => setState(() => _slide = index),
          itemCount: _slides.length,
          itemBuilder: (context, index) => Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(_slides[index].$1, fit: BoxFit.cover),
              ColoredBox(color: Colors.white.withValues(alpha: .73)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '“To have another language is to possess a second soul.”',
                style: TextStyle(
                  fontSize: 14,
                  color: EditorialColors.text,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const Spacer(),
              Text(
                _slides[_slide].$2,
                style: const TextStyle(
                  fontSize: 50,
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                  color: EditorialColors.primary,
                ),
              ),
              Text(
                _slides[_slide].$3,
                style: const TextStyle(
                  fontSize: 46,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                  color: EditorialColors.accent,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'TOEIC ELearning là nền tảng hỗ trợ người học tiếng Anh luyện tập linh hoạt, tiện lợi và dễ dàng sử dụng.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: EditorialColors.text,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () => context.go('/courses'),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Khám phá kho đề thi'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => context.push('/contact'),
                      child: const Text('Liên hệ hỗ trợ'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: 'Slide trước',
                      onPressed: _previous,
                      icon: const Icon(Icons.chevron_left),
                    ),
                  ),
                  for (var i = 0; i < _slides.length; i++)
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        tooltip: 'Slide ${i + 1}',
                        onPressed: () {
                          setState(() => _slide = i);
                          MediaQuery.disableAnimationsOf(context)
                              ? _controller.jumpToPage(i)
                              : _controller.animateToPage(
                                  i,
                                  duration: const Duration(milliseconds: 400),
                                  curve: Curves.easeInOut,
                                );
                        },
                        icon: Icon(
                          Icons.circle,
                          size: 10,
                          color: i == _slide
                              ? EditorialColors.accent
                              : EditorialColors.line,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: 'Slide sau',
                      onPressed: _next,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: _playing ? 'Tạm dừng' : 'Tiếp tục',
                      onPressed: () => setState(() {
                        _playing = !_playing;
                        _syncTimer();
                      }),
                      icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _learningPath(BuildContext context) => Container(
    color: EditorialColors.secondary,
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text(
          'TOEIC LISTENING AND READING',
          style: TextStyle(
            color: EditorialColors.accent,
            fontWeight: FontWeight.w700,
            letterSpacing: .6,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Luyện thi với lộ trình rõ ràng',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: EditorialColors.primary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Luyện tập theo từng đề, từng phần; xem lại kết quả và cải thiện kỹ năng mỗi ngày.',
          textAlign: TextAlign.center,
          style: TextStyle(color: EditorialColors.muted, height: 1.45),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Image.asset(
            'assets/images/home/lambai.jpg',
            height: 190,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Mỗi câu hỏi là một cơ hội để tiến bộ.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        const _PathStep(
          number: '01',
          title: 'Khám phá',
          detail: 'Xác định kỹ năng Listening và Reading cần cải thiện',
        ),
        const _PathStep(
          number: '02',
          title: 'Luyện tập',
          detail: 'Làm bài từng Part, Full Test 200 câu và chép chính tả',
        ),
        const _PathStep(
          number: '03',
          title: 'Bứt phá',
          detail: 'Xem lại đáp án, lời giải và theo dõi tiến bộ qua từng đề',
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => context.go('/courses'),
            child: const Text('Bắt đầu học ngay'),
          ),
        ),
      ],
    ),
  );

  Widget _featuredSection(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'NEWS',
          style: TextStyle(
            color: EditorialColors.accent,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        const Text(
          'Đề thi nổi bật',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          ErrorView(
            message: parseApiError(
              _error!,
              fallback: 'Không tải được đề thi nổi bật.',
            ),
            onRetry: _loadFeatured,
          )
        else if (_featured.isEmpty)
          const EmptyView(message: 'Chưa có đề thi nổi bật.')
        else
          for (final item in _featured) _HomeExamCard(item: item),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: () => context.go('/courses'),
            child: const Text('Xem danh sách đề thi'),
          ),
        ),
      ],
    ),
  );

  Widget _parts(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CẤU TRÚC BÀI THI TOEIC',
          style: TextStyle(
            color: EditorialColors.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Tổng quan 7 Parts',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _partSpecs.length; i++)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: EditorialColors.line),
              borderRadius: BorderRadius.circular(3),
            ),
            child: ListTile(
              minVerticalPadding: 10,
              title: Text(
                'Part ${i + 1} · ${_partSpecs[i].$1}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${i < 4 ? 'Listening' : 'Reading'} · ${_partSpecs[i].$2} câu',
              ),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => context.go(
                '/courses?category=${i < 4 ? 'LISTENING' : 'READING'}',
              ),
            ),
          ),
      ],
    ),
  );
}

const _partSpecs = [
  ('Mô tả ảnh', 6),
  ('Hỏi đáp', 25),
  ('Hội thoại', 39),
  ('Bài nói', 30),
  ('Ngữ pháp và từ vựng', 30),
  ('Hoàn thành văn bản', 16),
  ('Đọc hiểu', 54),
];

class _PathStep extends StatelessWidget {
  const _PathStep({
    required this.number,
    required this.title,
    required this.detail,
  });
  final String number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(
          '$number  ·  ',
          style: const TextStyle(
            color: EditorialColors.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text('$title: ', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(
          child: Text(
            detail,
            style: const TextStyle(color: EditorialColors.muted),
          ),
        ),
      ],
    ),
  );
}

class _HomeExamCard extends StatelessWidget {
  const _HomeExamCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final cover = (item['coverImageUrl'] ?? '').toString().trim();
    final isVip = item['isVip'] == true;
    final priceText = item['vipPriceVnd'] != null
        ? DateTimeUtils.formatVnd(item['vipPriceVnd'])
        : '';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 90,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(color: EditorialColors.secondary),
              child: cover.isNotEmpty
                  ? Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text(
                          'Chưa có ảnh',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: EditorialColors.muted,
                          ),
                        ),
                      ),
                    )
                  : const Center(
                      child: Text(
                        'Chưa có ảnh',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: EditorialColors.muted,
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
                    (item['titleTest'] ?? 'Đề TOEIC').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isVip
                        ? 'VIP${priceText.isEmpty ? '' : ' · $priceText'}'
                        : 'MIỄN PHÍ',
                    style: TextStyle(
                      color: isVip
                          ? EditorialColors.accent
                          : EditorialColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: () => context.push('/courses/${item['id']}'),
                      child: const Text('Chi tiết đề'),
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
