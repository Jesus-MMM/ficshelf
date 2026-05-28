import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/theme/colors.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../providers/reader_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/webview_provider.dart';
import '../../providers/database_provider.dart';

class ReaderPage extends ConsumerStatefulWidget {
  final int workId;
  final int initialChapter;
  const ReaderPage({super.key, required this.workId, required this.initialChapter});

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _showUi = true;
  Timer? _uiTimer;

  @override
  void initState() {
    super.initState();
    Future(() => ref.read(readerProvider(widget.workId).notifier).loadChapter(widget.initialChapter));
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _uiTimer?.cancel();
    super.dispose();
  }

  void _onWebViewCreated(InAppWebViewController controller) {
    final service = ref.read(webViewServiceProvider);
    service.attachController(controller);
    final ds = ref.read(ao3RemoteDataSourceProvider);
    ds.attachWebView(service);
    controller.loadUrl(urlRequest: URLRequest(url: WebUri('https://archiveofourown.org/')));
  }

  void _onScroll() {
    _showUi = true;
    _uiTimer?.cancel();
    _uiTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showUi = false);
    });
  }

  void _toggleUi() => setState(() => _showUi = !_showUi);

  @override
  Widget build(BuildContext context) {
    final readerState = ref.watch(readerProvider(widget.workId));
    final settingsAsync = ref.watch(settingsProvider);
    final settings = settingsAsync.valueOrNull ?? const SettingsEntity();
    // final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: _getReaderBackground(settings),
      body: GestureDetector(
        onTap: _toggleUi,
        child: Stack(
          children: [
            Column(
              children: [
                if (_showUi)
                  _buildAppBar(readerState, settings)
                      .animate()
                      .fadeIn(duration: UiConstants.fastAnimationDuration)
                      .slideY(begin: -1),
                Expanded(
                  child: readerState.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : readerState.error != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.error_outline, size: 48,
                                        color: _getReaderTextColor(settings).withValues(alpha: 0.5)),
                                    const SizedBox(height: 16),
                                    Text(
                                      readerState.error!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _getReaderTextColor(settings).withValues(alpha: 0.7),
                                        fontSize: settings.readerFontSize,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    OutlinedButton.icon(
                                      onPressed: () => ref.read(readerProvider(widget.workId).notifier)
                                          .loadChapter(readerState.currentChapter),
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                          controller: _scrollCtrl,
                          padding: EdgeInsets.symmetric(
                            horizontal: settings.readerMargin,
                            vertical: 16,
                          ),
                          children: [
                            Text(
                              'Chapter ${readerState.currentChapter}',
                              style: TextStyle(
                                fontSize: settings.readerFontSize * 1.2,
                                fontWeight: FontWeight.bold,
                                color: _getReaderTextColor(settings),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Html(
                              data: _getChapterText(readerState),
                              style: {
                                'body': Style(
                                  fontSize: FontSize(settings.readerFontSize),
                                  lineHeight: LineHeight(settings.readerLineHeight),
                                  color: _getReaderTextColor(settings),
                                  fontFamily: settings.readerFontFamily ?? 'Georgia',
                                  margin: Margins.zero,
                                  padding: HtmlPaddings.zero,
                                ),
                                'p': Style(
                                  margin: Margins.only(bottom: 16),
                                ),
                              },
                            ),
                            const SizedBox(height: 32),
                            Center(
                              child: Column(
                                children: [
                                  Text(
                                    '— End of Chapter —',
                                    style: TextStyle(
                                      color: _getReaderTextColor(settings).withValues(alpha: 0.5),
                                      fontSize: settings.readerFontSize * 0.9,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (readerState.currentChapter > 1)
                                        _ChapterButton(
                                          label: 'Previous',
                                          icon: Icons.chevron_left,
                                          onTap: () => ref.read(readerProvider(widget.workId).notifier).previousChapter(),
                                        ),
                                      const SizedBox(width: 16),
                                      if (readerState.currentChapter < readerState.totalChapters)
                                        _ChapterButton(
                                          label: 'Next',
                                          icon: Icons.chevron_right,
                                          onTap: () => ref.read(readerProvider(widget.workId).notifier).nextChapter(),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 48),
                          ],
                        ),
                ),
                if (_showUi)
                  _buildBottomBar(readerState, settings)
                      .animate()
                      .fadeIn(duration: UiConstants.fastAnimationDuration)
                      .slideY(begin: 1),
              ],
            ),
            if (!_showUi)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: () => ref.read(readerProvider(widget.workId).notifier).previousChapter(),
                  child: Container(width: 60, color: Colors.transparent),
                ),
              ),
            if (!_showUi)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: () => ref.read(readerProvider(widget.workId).notifier).nextChapter(),
                  child: Container(width: 60, color: Colors.transparent),
                ),
              ),
            Positioned(
              left: -1,
              top: -1,
              child: SizedBox(
                width: 1,
                height: 1,
                child: Opacity(
                  opacity: 0,
                  child: InAppWebView(
                    initialUrlRequest: URLRequest(url: WebUri('about:blank')),
                    initialSettings: InAppWebViewSettings(
                      javaScriptEnabled: true,
                      domStorageEnabled: true,
                    ),
                    onWebViewCreated: _onWebViewCreated,
                    onLoadStop: (controller, url) {
                      ref.read(webViewServiceProvider).onPageLoadStop();
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ReaderState readerState, SettingsEntity settings) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text('Ch. ${readerState.currentChapter}'),
      centerTitle: true,
      actions: [
        IconButton(
          icon: const Icon(Icons.text_fields),
          onPressed: () => ref.read(readerProvider(widget.workId).notifier).toggleSettings(),
        ),
        IconButton(
          icon: const Icon(Icons.description),
          onPressed: _showChapterList,
        ),
      ],
    );
  }

  Widget _buildBottomBar(ReaderState readerState, SettingsEntity settings) {
    final progress = readerState.totalChapters > 0
        ? readerState.currentChapter / readerState.totalChapters
        : 0.0;
    return Container(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.white24,
            color: AppColors.primary,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${readerState.currentChapter}/${readerState.totalChapters}'),
                if (settings.readerShowTimeRemaining)
                  Text(TextUtils.readingTime(2000)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showChapterList() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SizedBox(
        height: 400,
        child: Column(
          children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Chapters', style: Theme.of(context).textTheme.titleLarge),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: 50,
                itemBuilder: (_, i) => ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text('Chapter ${i + 1}'),
                  selected: i + 1 == ref.read(readerProvider(widget.workId)).currentChapter,
                  onTap: () {
                    Navigator.pop(context);
                    ref.read(readerProvider(widget.workId).notifier).loadChapter(i + 1);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getChapterText(ReaderState state) {
    if (state.chapters.isEmpty) return '';
    final chapter = state.chapters.where((c) {
      return c.valueOrNull?.number == state.currentChapter;
    }).firstOrNull?.valueOrNull;
    return chapter?.text ?? '';
  }

  Color _getReaderBackground(SettingsEntity settings) {
    if (settings.useAmoledDark) return Colors.black;
    if (settings.useSepiaMode) return const Color(0xFFF5E6C8);
    return Theme.of(context).scaffoldBackgroundColor;
  }

  Color _getReaderTextColor(SettingsEntity settings) {
    if (settings.useAmoledDark || settings.themeMode == ThemeMode.dark) {
      return const Color(0xFFE6EDF3);
    }
    if (settings.useSepiaMode) return const Color(0xFF1F2328);
    return const Color(0xFF1F2328);
  }
}

class _ChapterButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ChapterButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
