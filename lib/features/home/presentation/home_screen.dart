import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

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
      final page = await ref
          .read(authRepositoryProvider)
          .examCatalog(page: 1, size: 10, category: 'ALL');
      _featured = (page['content'] as List? ?? const [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .take(2)
          .toList();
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
                  FilledButton.icon(
                    onPressed: () => context.go('/courses'),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Khám phá kho đề thi'),
                  ),
                  OutlinedButton(
                    onPressed: () => context.go('/courses'),
                    child: const Text('Danh sách đề thi'),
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
                      width: 36,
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
                          size: 9,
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
          'TOEIC LISTENING & READING',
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
          title: 'Explore',
          detail: 'Khám phá kỹ năng cần cải thiện',
        ),
        const _PathStep(
          number: '02',
          title: 'Practice',
          detail: 'Luyện tập và thử thách bản thân',
        ),
        const _PathStep(
          number: '03',
          title: 'Improve',
          detail: 'Nhìn lại kết quả và tiến bộ',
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
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          ErrorView(
            message: 'Không tải được đề thi nổi bật.',
            onRetry: _loadFeatured,
          )
        else if (_featured.isEmpty)
          const EmptyView(message: 'Chưa có đề thi nổi bật.')
        else
          for (final item in _featured) _HomeExamCard(item: item),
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
        for (var i = 0; i < _partTitles.length; i++)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: EditorialColors.line),
              borderRadius: BorderRadius.circular(3),
            ),
            child: ListTile(
              minVerticalPadding: 10,
              title: Text(
                'Part ${i + 1} · ${_partTitles[i]}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(i < 4 ? 'Listening' : 'Reading'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => context.go('/courses'),
            ),
          ),
      ],
    ),
  );
}

const _partTitles = [
  'Mô tả ảnh',
  'Hỏi đáp',
  'Hội thoại',
  'Bài nói',
  'Ngữ pháp và từ vựng',
  'Hoàn thành văn bản',
  'Đọc hiểu',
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
  Widget build(BuildContext context) => Card(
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
            color: EditorialColors.secondary,
            child: item['coverImageUrl'] is String
                ? Image.network(
                    item['coverImageUrl'] as String,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(
                      child: Text('Chưa có ảnh', textAlign: TextAlign.center),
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
                  item['isVip'] == true
                      ? 'VIP · ${item['vipPriceVnd'] ?? ''} đ'
                      : 'MIỄN PHÍ',
                  style: const TextStyle(
                    color: EditorialColors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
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
