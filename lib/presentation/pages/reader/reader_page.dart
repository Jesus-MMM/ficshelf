import '../../providers/download_provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../../domain/entities/bookmark_entity.dart';
import '../../providers/library_provider.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/translation_constants.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../../domain/entities/translation_entity.dart';
import '../../providers/reader_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/translation_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/skeletons.dart';
import '../../widgets/reader/reader_settings_sheet.dart';
import '../../widgets/reader/translation_sheet.dart';

/// Lector de capítulos.
///
/// Lo que hace bien y antes no hacía: el progreso se guarda en el historial cada
/// pocos segundos, al cambiar de capítulo y al salir, y se restaura al reabrir
/// la obra. El panel de ajustes existe y escribe en los ajustes persistidos. El
/// papel de lectura sale de la paleta del tema, y el tiempo restante se calcula
/// con las palabras reales del capítulo en vez de una cifra inventada.
///
/// El texto se mantiene en un `ListView` con clave estable para que ocultar los
/// controles no vuelva a crear la lista y salte al inicio del capítulo.
class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({
    super.key,
    required this.workId,
    required this.initialChapter,
    this.initialOffset,
    this.edition,
  });

  final int workId;
  final String? edition;
  final double? initialOffset;
  final int initialChapter;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  late String? _edition = widget.edition;
  final ScrollController _scrollCtrl = ScrollController(
    keepScrollOffset: false,
  );
  final _progress = ValueNotifier<double>(0);
  Timer? _scrollTimer;
  Timer? _advance;
  FlutterTts? _speech;
  int _speechRun = 0;
  bool _speaking = false;
  bool _touching = false;
  late final AppLifecycleListener _lifecycle;

  Future<void> _wake(bool enabled) async {
    try {
      await const MethodChannel(
        'ficshelf/reader',
      ).invokeMethod<void>('keepScreenOn', enabled);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  void _configure(SettingsEntity settings) {
    ref.read(readerProvider(widget.workId).notifier).prefetchCount =
        settings.prefetchCount;
    _wake(settings.readerKeepScreenOn);
    _scrollTimer?.cancel();
    if (!settings.readerAutoScroll) return;
    _scrollTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!_scrollCtrl.hasClients ||
          _touching ||
          _chromeVisible.value ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final pos = _scrollCtrl.position;
      if (!pos.isScrollingNotifier.value && pos.extentAfter > 0) {
        _scrollCtrl.jumpTo(
          (pos.pixels + settings.readerAutoScrollSpeed * 1.98).clamp(
            0.0,
            pos.maxScrollExtent,
          ),
        );
      }
    });
  }

  void _stopSpeech() {
    _speechRun++;
    _speech?.stop();
    _speaking = false;
  }

  Future<void> _speak(String html, SettingsEntity settings) async {
    if (_speaking) {
      setState(_stopSpeech);
      return;
    }
    final run = ++_speechRun;
    final speech = _speech ??= FlutterTts();
    setState(() => _speaking = true);
    try {
      await speech.awaitSpeakCompletion(true);
      await speech.setSpeechRate(settings.ttsSpeed * .5);
      await speech.setPitch(settings.ttsPitch);
      final text = TextUtils.stripHtml(html);
      for (final chunk in RegExp(
        r'.{1,3000}(?:\s|$)|.{1,3000}',
        dotAll: true,
        unicode: true,
      ).allMatches(text)) {
        if (!mounted || run != _speechRun) return;
        if (await speech.speak(chunk[0]!) != 1) break;
      }
    } catch (_) {
      if (mounted) context.showSnackBar('Speech unavailable on this device');
    } finally {
      if (mounted && run == _speechRun) setState(() => _speaking = false);
    }
  }

  Future<void> _bookmark(ReaderState state) async {
    if (!_scrollCtrl.hasClients) return;
    final offset = _scrollCtrl.offset.round();
    final result = await ref
        .read(libraryRepositoryProvider)
        .addBookmark(
          BookmarkEntity(
            id: 'position:${widget.workId}:${state.currentChapter}:$offset',
            workId: widget.workId,
            workTitle: state.workTitle ?? 'Work ${widget.workId}',
            createdAt: DateTime.now(),
            tags: [
              'Chapter ${state.currentChapter}',
              '${(_progress.value * 100).round()}%',
            ],
          ),
        );
    if (!mounted) return;
    ref.invalidate(bookmarksProvider);
    context.showSnackBar(
      result.when(
        (_) => 'Position saved in Library',
        (_) => 'Could not save position',
      ),
    );
  }

  /// Controles visibles: se ocultan solos tras unos segundos de lectura.
  ///
  /// Vive en un [ValueNotifier] propio para que alternar los controles no
  /// reconstruya el texto del capítulo (que es lo caro de construir).
  final ValueNotifier<bool> _chromeVisible = ValueNotifier<bool>(true);
  Timer? _hideChromeTimer;

  /// Capítulo para el que ya se restauró la posición, para no saltar dos veces.
  int? _restoredForChapter;

  /// Último `Html` construido y la firma de los ajustes con la que se creó.
  /// Reutilizar el widget evita reconstruir los `InlineSpan` del capítulo.
  _HtmlCacheKey? _htmlCacheKey;
  Html? _cachedHtml;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _lifecycle = AppLifecycleListener(
      onPause: () {
        _wake(false);
        _stopSpeech();
      },
      onResume: () {
        setState(() {});
        _configure(
          ref.read(settingsProvider).valueOrNull ?? const SettingsEntity(),
        );
      },
    );
    _configure(
      ref.read(settingsProvider).valueOrNull ?? const SettingsEntity(),
    );

    // Un cambio de idioma o de proveedor llega por los ajustes, sin pasar por
    // el lector: se escucha aquí para volver a pedir la traducción al momento.
    ref.listenManual<AsyncValue<SettingsEntity>>(settingsProvider, (
      previous,
      next,
    ) {
      final after = next.valueOrNull;
      if (after == null) return;
      _configure(after);
      final before = previous?.valueOrNull;
      // La primera vez que llegan los ajustes no hay nada con qué comparar, pero
      // el capítulo puede llevar esperando traducción desde antes de que
      // cargaran.
      if (before == null) {
        _syncTranslation();
        return;
      }
      if (before.translationSourceLanguage != after.translationSourceLanguage ||
          before.translationTargetLanguage != after.translationTargetLanguage ||
          before.translationProvider != after.translationProvider) {
        _syncTranslation();
      }
    });

    // Cada capítulo nuevo se pide por separado: la traducción va por capítulo,
    // no por obra.
    ref.listenManual<ReaderState>(readerProvider(widget.workId), (
      previous,
      next,
    ) {
      if (previous?.currentChapter != next.currentChapter) {
        _restoredForChapter = null;
        _advance?.cancel();
        _stopSpeech();
      }
      if (next.currentEntity != null &&
          previous?.currentEntity != next.currentEntity) {
        _syncTranslation();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _progress.dispose();
    _scrollTimer?.cancel();
    _advance?.cancel();
    _stopSpeech();
    _wake(false);
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _hideChromeTimer?.cancel();
    _chromeVisible.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    final notifier = ref.read(readerProvider(widget.workId).notifier);
    await notifier.loadSavedProgress();
    if (!mounted) return;
    await notifier.loadChapter(widget.initialChapter);
  }

  /// Pide la traducción del capítulo actual si los ajustes lo piden.
  ///
  /// Es idempotente (ver `ChapterTranslationNotifier.sync`), así que se puede
  /// llamar en cada cambio de capítulo o de configuración sin miedo a duplicar
  /// peticiones.
  void _syncTranslation() {
    if (!mounted || _edition != null) return;
    final state = ref.read(readerProvider(widget.workId));
    unawaited(
      ref
          .read(chapterTranslationProvider(widget.workId).notifier)
          .sync(
            chapterNumber: state.currentChapter,
            html: state.currentEntity?.text,
          ),
    );
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final position = _scrollCtrl.position;

    final notifier = ref.read(readerProvider(widget.workId).notifier);
    notifier.reportScrollPosition(position.pixels);
    _progress.value = position.maxScrollExtent <= 0
        ? 1
        : (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0);
    if (position.extentAfter > 1) {
      _advance?.cancel();
      _advance = null;
    } else if (position.maxScrollExtent > 0 &&
        ref.read(settingsProvider).valueOrNull?.continuousReading == true) {
      _advance ??= Timer(const Duration(milliseconds: 900), () {
        if (mounted &&
            !_speaking &&
            ModalRoute.of(context)?.isCurrent == true &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          notifier.nextChapter();
        }
      });
    }

    // Llegar al final del capítulo cuenta como haberlo terminado (el notifier
    // es idempotente, así que no vuelve a escribir en cada frame).
    if (position.pixels >= position.maxScrollExtent - UiConstants.spaceXl) {
      unawaited(notifier.markChapterFinished());
    }
  }

  void _scheduleHideChrome() {
    if (!_chromeVisible.value) return;
    _hideChromeTimer?.cancel();
    _hideChromeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) _chromeVisible.value = false;
    });
  }

  void _toggleChrome() {
    _chromeVisible.value = !_chromeVisible.value;
    if (_chromeVisible.value) {
      _scheduleHideChrome();
    } else {
      _hideChromeTimer?.cancel();
    }
  }

  /// Restaura la posición guardada una vez que el capítulo ya está en pantalla.
  ///
  /// Se llama desde `build()`: tocar el controller aquí solo es seguro con el
  /// capítulo ya renderizado. Mientras hay skeleton no existe el ListView y el
  /// controller no está atado a ninguna scroll view (`hasClients == false`),
  /// así que leer `position` lanzaba
  /// "ScrollController not attached to any scroll views" justo al entrar al
  /// lector cuando la obra tenía progreso guardado.
  void _maybeRestorePosition(ReaderState state) {
    final offset =
        (state.currentChapter == widget.initialChapter
            ? widget.initialOffset
            : null) ??
        ref.read(readerProvider(widget.workId).notifier).positionToRestore;
    if (_restoredForChapter == state.currentChapter) return;
    // Sin capítulo en pantalla (skeleton o error) todavía no hay nada que
    // restaurar: el build posterior, con el ListView ya montado, lo hará.
    if (state.currentEntity == null) return;

    _restoredForChapter = state.currentChapter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      // El extent real puede diferir del guardado (fuente, interlineado...):
      // se recorta al máximo en vez de descartar la restauración.
      if (ref.read(readerProvider(widget.workId)).currentChapter !=
          state.currentChapter) {
        return;
      }
      if (offset == null) {
        _onScroll();
        return;
      }
      final target = offset
          .clamp(0.0, _scrollCtrl.position.maxScrollExtent)
          .toDouble();
      _scrollCtrl.jumpTo(target);
      _onScroll();
      context.showSnackBar('Resumed where you left off');
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readerProvider(widget.workId));
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const SettingsEntity();
    final translationState = ref.watch(
      chapterTranslationProvider(widget.workId),
    );
    final notifier = ref.read(readerProvider(widget.workId).notifier);
    final paper = _paperFor(context, settings);

    final language = _edition;
    final offline = language == null || language == 'original'
        ? null
        : ref.watch(
            offlineTranslationProvider((
              work: widget.workId,
              chapter: state.currentChapter,
              language: language,
            )),
          );
    if (offline?.isLoading != true) _maybeRestorePosition(state);
    _applySystemUi(settings);

    final chapter = state.currentEntity;
    final translation = language == null
        ? translationState.translationFor(state.currentChapter)
        : offline?.valueOrNull;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: paper.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: paper.background,
        systemNavigationBarIconBrightness: paper.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: paper.background,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (event) {
            if (state.isLoading) return;
            final speed = event.primaryVelocity ?? 0;
            if (speed < -350) notifier.nextChapter();
            if (speed > 350) notifier.previousChapter();
          },
          onTap: _toggleChrome,
          child: Stack(
            children: [
              // Las barras se superponen sin cambiar el viewport ni el offset.
              Positioned.fill(
                child: SafeArea(
                  child: Listener(
                    onPointerDown: (_) => _touching = true,
                    onPointerUp: (_) => _touching = false,
                    onPointerCancel: (_) => _touching = false,
                    child: offline?.isLoading == true
                        ? ReaderSkeleton(paper: paper)
                        : _buildContent(
                            state,
                            settings,
                            paper,
                            notifier,
                            // El capítulo traducido sustituye al original sólo si
                            // existe: mientras llega, o si falla, se lee en su
                            // idioma, que siempre es mejor que un hueco.
                            translation?.html ?? chapter?.text ?? '',
                            translation: translation,
                            isTranslating:
                                language == null &&
                                translationState.isTranslating(
                                  state.currentChapter,
                                ),
                            translationError:
                                offline != null && translation == null
                                ? 'Translation unavailable. Showing original.'
                                : language == null &&
                                      translationState.errorChapter ==
                                          state.currentChapter
                                ? translationState.error
                                : null,
                            onRetryTranslation: offline != null
                                ? () => _showTranslation(state)
                                : () => unawaited(
                                    ref
                                        .read(
                                          chapterTranslationProvider(
                                            widget.workId,
                                          ).notifier,
                                        )
                                        .retranslate(
                                          chapterNumber: state.currentChapter,
                                          html: chapter?.text,
                                        ),
                                  ),
                            onOpenTranslation: () => _showTranslation(state),
                          ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _ReaderChromeSlot(
                  visible: _chromeVisible,
                  builder: (context) => _ReaderTopBar(
                    state: state,
                    paper: paper,
                    tools: PopupMenuButton<String>(
                      tooltip: 'Reading tools',
                      icon: Icon(Icons.more_vert, color: paper.text),
                      onSelected: (value) {
                        if (value == 'save') _bookmark(state);
                        if (value == 'speak') {
                          _speak(
                            translation?.html ?? chapter?.text ?? '',
                            settings,
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'save',
                          enabled: chapter != null,
                          child: const Text('Bookmark position'),
                        ),
                        if (settings.ttsEnabled)
                          PopupMenuItem(
                            value: 'speak',
                            enabled: chapter != null,
                            child: Text(
                              _speaking ? 'Stop reading' : 'Read aloud',
                            ),
                          ),
                      ],
                    ),
                    onClose: () => context.pop(),
                    onSettings: () => ReaderSettingsSheet.show(context),
                    onChapters: () => _showChapterList(state),
                    onTranslate: () => _showTranslation(state),
                    onWorkInfo: () => context.push('/work/${widget.workId}'),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _ReaderChromeSlot(
                  visible: _chromeVisible,
                  builder: (context) => ValueListenableBuilder<double>(
                    valueListenable: _progress,
                    builder: (_, fraction, child) => _ReaderBottomBar(
                      fraction: fraction,
                      state: state,
                      settings: settings,
                      paper: paper,
                    ),
                  ),
                ),
              ),
              // Zonas de cambio de capítulo en los bordes: se muestran con el
              // texto de Ajustes, porque se pueden desactivar.
              Positioned.fill(
                child: _ReaderChromeSlot(
                  visible: _chromeVisible,
                  inverted: true,
                  builder: (context) => settings.readerTapToScroll
                      ? Stack(
                          children: [
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: 56,
                              child: _EdgeTap(
                                icon: Icons.chevron_left_rounded,
                                paper: paper,
                                onTap: notifier.previousChapter,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 0,
                              bottom: 0,
                              width: 56,
                              child: _EdgeTap(
                                icon: Icons.chevron_right_rounded,
                                paper: paper,
                                onTap: notifier.nextChapter,
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    ReaderState state,
    SettingsEntity settings,
    ReaderPaper paper,
    ReaderNotifier notifier,
    String text, {
    TranslatedChapter? translation,
    required bool isTranslating,
    required String? translationError,
    required VoidCallback onRetryTranslation,
    required VoidCallback onOpenTranslation,
  }) {
    if (state.isLoading && state.currentEntity == null) {
      return ReaderSkeleton(paper: paper);
    }
    if (state.error != null && state.currentEntity == null) {
      return AppErrorView(
        error: state.error,
        onRetry: () => ref
            .read(readerProvider(widget.workId).notifier)
            .loadChapter(state.currentChapter),
      );
    }

    final isLast =
        state.totalChapters > 0 && state.currentChapter >= state.totalChapters;
    final wordCount = state.currentWordCount;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return NotificationListener<ScrollStartNotification>(
      onNotification: (event) {
        if (event.depth == 0 && event.dragDetails != null) {
          _hideChromeTimer?.cancel();
          _chromeVisible.value = false;
        }
        return false;
      },
      child: ListView(
        key: ValueKey(state.currentChapter),
        controller: _scrollCtrl,
        padding: EdgeInsets.symmetric(
          horizontal: settings.readerMargin,
          // Deja el título y las acciones finales accesibles con barras visibles.
          vertical: kMinInteractiveDimension + UiConstants.spaceLg,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: UiConstants.maxReadingWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 3,
                    decoration: BoxDecoration(
                      color: paper.accent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.currentTitle,
                    style: ReaderTypography.chapterTitle(
                      fontSize: settings.readerFontSize * 1.48,
                      fontFamily: ReaderFonts.familyFor(
                        settings.readerFontFamily,
                      ),
                      color: paper.text,
                      textScale: textScale,
                    ),
                  ),
                  const SizedBox(height: UiConstants.spaceSm),
                  Text(
                    [
                      if (state.currentTitle !=
                          'Chapter ${state.currentChapter}')
                        'Chapter ${state.currentChapter}${state.totalChapters > 0 ? ' of ${state.totalChapters}' : ''}'
                      else if (state.totalChapters > 0)
                        '${state.totalChapters} chapters',
                      if (wordCount > 0) TextUtils.readingTime(wordCount),
                    ].join(' · '),
                    style: ReaderTypography.meta(
                      fontSize: settings.readerFontSize * 0.85,
                      color: paper.mutedText,
                    ),
                  ),
                  const SizedBox(height: UiConstants.spaceXl),
                  _TranslationStatus(
                    paper: paper,
                    isTranslating: isTranslating,
                    translation: translation,
                    targetLabel: TranslationConstants.shortLabelOf(
                      settings.translationTargetLanguage,
                    ),
                    error: translationError,
                    onRetry: onRetryTranslation,
                    onTap: onOpenTranslation,
                  ),
                  _htmlFor(text, settings, paper, textScale),
                  const SizedBox(height: UiConstants.sectionPadding),
                  _ChapterEnd(
                    isLast: isLast,
                    paper: paper,
                    onPrevious: state.currentChapter > 1
                        ? notifier.previousChapter
                        : null,
                    onNext: isLast ? null : notifier.nextChapter,
                    onFinish: isLast ? () => _finish(notifier) : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construye el `Html` del capítulo una sola vez mientras no cambien ni el
  /// texto ni los ajustes tipográficos ni el papel.
  ///
  /// La precarga y el progreso pueden actualizar el lector sin cambiar el texto.
  Html _htmlFor(
    String text,
    SettingsEntity settings,
    ReaderPaper paper,
    double textScale,
  ) {
    final key = (
      text: text,
      fontSize: settings.readerFontSize,
      lineHeight: settings.readerLineHeight,
      fontFamily: ReaderFonts.familyFor(settings.readerFontFamily),
      textColor: paper.text,
      mutedColor: paper.mutedText,
      textScale: textScale,
    );
    final cached = _cachedHtml;
    if (cached != null && _htmlCacheKey == key) return cached;

    _htmlCacheKey = key;
    return _cachedHtml = Html(
      data: text,
      style: {
        'body': Style(
          fontSize: FontSize(settings.readerFontSize * textScale),
          lineHeight: LineHeight(settings.readerLineHeight),
          color: paper.text,
          fontFamily: key.fontFamily,
          margin: Margins.zero,
          padding: HtmlPaddings.zero,
        ),
        'p': Style(margin: Margins.only(bottom: settings.readerFontSize)),
        'blockquote': Style(
          padding: HtmlPaddings(left: HtmlPadding(UiConstants.spaceMd)),
          color: paper.mutedText,
        ),
      },
    );
  }

  Future<void> _finish(ReaderNotifier notifier) async {
    await notifier.markChapterFinished();
    if (!mounted) return;
    context.showSnackBar('Marked as read');
  }

  void _showChapterList(ReaderState state) {
    AppSheet.show<void>(
      context: context,
      child: ChapterListSheet(
        totalChapters: state.totalChapters,
        currentChapter: state.currentChapter,
        onSelect: (chapter) {
          Navigator.of(context).pop();
          ref.read(readerProvider(widget.workId).notifier).loadChapter(chapter);
        },
      ),
    );
  }

  Future<void> _showTranslation(ReaderState state) async {
    final versions = (await ref.read(downloadsProvider.future)).where(
      (d) =>
          d.workId == widget.workId &&
          d.targetLanguage != null &&
          d.downloadedChapters >= state.currentChapter,
    );
    if (!mounted) return;
    if (versions.isNotEmpty || _edition != null) {
      final selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: const Text('Original'),
                leading: const Icon(Icons.menu_book_outlined),
                selected: _edition == 'original',
                onTap: () => Navigator.pop(ctx, 'original'),
              ),
              for (final edition in versions)
                ListTile(
                  title: Text(
                    TranslationConstants.labelOf(edition.targetLanguage!),
                  ),
                  subtitle: const Text('Downloaded'),
                  selected: _edition == edition.targetLanguage,
                  leading: const Icon(Icons.offline_pin_outlined),
                  onTap: () => Navigator.pop(ctx, edition.targetLanguage),
                ),
              ListTile(
                title: const Text('Translation settings'),
                leading: const Icon(Icons.translate),
                onTap: () => Navigator.pop(ctx, 'settings'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || selected == null) return;
      _stopSpeech();
      setState(() => _edition = selected == 'settings' ? null : selected);
      if (selected != 'settings') return;
    }
    TranslationSheet.show(
      context,
      workId: widget.workId,
      chapterNumber: state.currentChapter,
      chapterHtml: state.currentEntity?.text,
    );
  }

  /// El papel depende del tema y de las preferencias ya existentes.
  ReaderPaper _paperFor(BuildContext context, SettingsEntity settings) {
    final brightness = Theme.of(context).brightness;
    final choice = ReaderPaperChoice.fromSettings(settings, brightness);
    return ReaderPaperChoice.paperFor(choice);
  }

  void _applySystemUi(SettingsEntity settings) {
    final mode = settings.readerFullScreen
        ? SystemUiMode.immersiveSticky
        : SystemUiMode.edgeToEdge;
    if (_lastSystemUiMode == mode) return;
    _lastSystemUiMode = mode;
    SystemChrome.setEnabledSystemUIMode(mode);
  }

  SystemUiMode? _lastSystemUiMode;
}

/// Barra superior del lector.
class _ReaderTopBar extends StatelessWidget {
  const _ReaderTopBar({
    required this.state,
    required this.paper,
    required this.tools,
    required this.onClose,
    required this.onSettings,
    required this.onChapters,
    required this.onTranslate,
    required this.onWorkInfo,
  });

  final ReaderState state;
  final ReaderPaper paper;
  final Widget tools;
  final VoidCallback onClose;
  final VoidCallback onSettings;
  final VoidCallback onChapters;
  final VoidCallback onTranslate;
  final VoidCallback onWorkInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: paper.background,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Close reader',
              icon: const Icon(Icons.close_rounded),
              color: paper.text,
              onPressed: onClose,
            ),
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.zero,
                  foregroundColor: paper.text,
                ),
                onPressed: onWorkInfo,
                child: Tooltip(
                  message: 'Work info',
                  child: Text.rich(
                    TextSpan(
                      children: [
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: paper.accent,
                          ),
                        ),
                        TextSpan(text: '  ${state.workTitle ?? 'Reader'}'),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: paper.text,
                      fontSize: 13,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Chapters',
              icon: const Icon(Icons.list_rounded),
              color: paper.text,
              onPressed: onChapters,
            ),
            IconButton(
              tooltip: 'Translate',
              icon: const Icon(Icons.translate_rounded),
              color: paper.text,
              onPressed: onTranslate,
            ),
            IconButton(
              tooltip: 'Reading settings',
              icon: const Icon(Icons.text_fields_rounded),
              color: paper.text,
              onPressed: onSettings,
            ),
            tools,
          ],
        ),
      ),
    );
  }
}

/// Barra inferior: progreso de la obra y tiempo restante real del capítulo.
class _ReaderBottomBar extends StatelessWidget {
  final double fraction;
  const _ReaderBottomBar({
    required this.fraction,
    required this.state,
    required this.settings,
    required this.paper,
  });

  final ReaderState state;
  final SettingsEntity settings;
  final ReaderPaper paper;

  @override
  Widget build(BuildContext context) {
    final progress = fraction;
    final words = (state.currentWordCount * (1 - fraction)).ceil();
    return Container(
      color: paper.background,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: paper.outline,
              valueColor: AlwaysStoppedAnimation(paper.accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                UiConstants.spaceLg,
                UiConstants.spaceSm,
                UiConstants.spaceLg,
                UiConstants.spaceSm,
              ),
              child: Row(
                children: [
                  Text(
                    '${(fraction * 100).round()}% · ${state.currentChapter}/${state.totalChapters > 0 ? state.totalChapters : '?'}',
                    style: TextStyle(color: paper.mutedText, fontSize: 12),
                  ),
                  const Spacer(),
                  if (settings.readerShowTimeRemaining && words > 0)
                    Text(
                      '${TextUtils.readingTime(words)} left',
                      style: TextStyle(color: paper.mutedText, fontSize: 12),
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

/// Estado de la traducción del capítulo, justo encima del texto.
///
/// Es una línea discreta y no una alerta: traducir es una acción opcional sobre
/// el texto que ya se está leyendo, así que sólo aparece cuando hay algo que
/// decir (traduciendo, traducido o el error con su reintento).
class _TranslationStatus extends StatelessWidget {
  const _TranslationStatus({
    required this.paper,
    required this.isTranslating,
    required this.translation,
    required this.targetLabel,
    required this.error,
    required this.onRetry,
    required this.onTap,
  });

  final ReaderPaper paper;
  final bool isTranslating;
  final TranslatedChapter? translation;

  /// Idioma destino configurado. Se muestra mientras se traduce, cuando aún no
  /// hay ningún resultado del que leerlo.
  final String targetLabel;

  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (isTranslating) {
      return _row(
        icon: null,
        child: Row(
          children: [
            SizedBox(
              width: UiConstants.smallIconSize,
              height: UiConstants.smallIconSize,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(paper.mutedText),
              ),
            ),
            const SizedBox(width: UiConstants.spaceSm),
            Text(
              'Translating to $targetLabel',
              style: TextStyle(color: paper.mutedText, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return _row(
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.error,
        child: Text(
          error!,
          style: TextStyle(color: paper.mutedText, fontSize: 12),
        ),
        trailing: TextButton(
          onPressed: onRetry,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, UiConstants.minTapTarget - 16),
            padding: const EdgeInsets.symmetric(
              horizontal: UiConstants.spaceSm,
            ),
          ),
          child: const Text('Retry'),
        ),
      );
    }

    if (translation == null || translation!.isAlreadyInTarget) {
      return const SizedBox.shrink();
    }

    return _row(
      icon: Icons.translate_rounded,
      child: Text(
        '${TranslationConstants.shortLabelOf(translation!.sourceLanguage)} → '
        '${TranslationConstants.shortLabelOf(translation!.targetLanguage)}'
        ' · ${translation!.provider.label}',
        style: TextStyle(color: paper.mutedText, fontSize: 12),
      ),
      trailing: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, UiConstants.minTapTarget - 16),
          padding: const EdgeInsets.symmetric(horizontal: UiConstants.spaceSm),
        ),
        child: const Text('Change'),
      ),
    );
  }

  Widget _row({
    IconData? icon,
    Color? iconColor,
    required Widget child,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: UiConstants.spaceMd),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: UiConstants.smallIconSize,
              color: iconColor ?? paper.mutedText,
            ),
            const SizedBox(width: UiConstants.spaceXs),
          ],
          Expanded(child: child),
          ?trailing,
        ],
      ),
    );
  }
}

/// Fin del capítulo: navegación hacia atrás, adelante o cierre.
class _ChapterEnd extends StatelessWidget {
  const _ChapterEnd({
    required this.isLast,
    required this.paper,
    this.onPrevious,
    this.onNext,
    this.onFinish,
  });

  final bool isLast;
  final ReaderPaper paper;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final onPaper = paper.brightness == Brightness.dark
        ? Colors.black
        : Colors.white;
    return Column(
      children: [
        Text(
          '— End of chapter —',
          style: TextStyle(
            color: paper.mutedText,
            fontSize: 13,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: UiConstants.spaceLg),
        if (isLast && onFinish != null)
          FilledButton.icon(
            onPressed: onFinish,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Finish this work'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(UiConstants.minTapTarget),
              backgroundColor: paper.accent,
              foregroundColor: onPaper,
            ),
          ),
        if ((onPrevious != null || onNext != null)) ...[
          const SizedBox(height: UiConstants.spaceMd),
          Row(
            children: [
              if (onPrevious != null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPrevious,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Previous'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: paper.text,
                      side: BorderSide(color: paper.outline),
                      minimumSize: const Size.fromHeight(
                        UiConstants.minTapTarget,
                      ),
                    ),
                  ),
                ),
              if (onPrevious != null && onNext != null)
                const SizedBox(width: UiConstants.spaceMd),
              if (onNext != null)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onNext,
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Next'),
                    style: FilledButton.styleFrom(
                      backgroundColor: paper.accent,
                      foregroundColor: onPaper,
                      minimumSize: const Size.fromHeight(
                        UiConstants.minTapTarget,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Zona táctil invisible en el borde para cambiar de capítulo.
class _EdgeTap extends StatelessWidget {
  const _EdgeTap({
    required this.icon,
    required this.paper,
    required this.onTap,
  });

  final IconData icon;
  final ReaderPaper paper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: paper.text.withValues(alpha: 0.06),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: paper.mutedText, size: 20),
        ),
      ),
    );
  }
}

/// Firma de los datos que afectan al `Html` renderizado.
typedef _HtmlCacheKey = ({
  String text,
  double fontSize,
  double lineHeight,
  String? fontFamily,
  Color textColor,
  Color mutedColor,
  double textScale,
});

/// Hueco de las barras y zonas táctiles del lector.
///
/// Escucha [visible] por su cuenta: mostrar u ocultar los controles sólo
/// reconstruye este widget, sin tocar el contenido del capítulo.
class _ReaderChromeSlot extends StatelessWidget {
  const _ReaderChromeSlot({
    required this.visible,
    required this.builder,
    this.inverted = false,
  });

  final ValueListenable<bool> visible;
  final WidgetBuilder builder;
  final bool inverted;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: visible,
    builder: (context, shown, _) {
      if (inverted) return shown ? const SizedBox.shrink() : builder(context);
      return IgnorePointer(
        ignoring: !shown,
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : UiConstants.fastAnimationDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeIn,
          child: shown ? builder(context) : null,
        ),
      );
    },
  );
}

/// Lista de capítulos del lector.
class ChapterListSheet extends StatefulWidget {
  const ChapterListSheet({
    super.key,
    required this.totalChapters,
    required this.currentChapter,
    required this.onSelect,
  });

  final int totalChapters;
  final int currentChapter;
  final ValueChanged<int> onSelect;

  @override
  State<ChapterListSheet> createState() => _ChapterListSheetState();
}

class _ChapterListSheetState extends State<ChapterListSheet> {
  ScrollController? _scroll;
  double get _extent => 44 + MediaQuery.textScalerOf(context).scale(20);

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalChapters = widget.totalChapters;
    final currentChapter = widget.currentChapter;
    final onSelect = widget.onSelect;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Chapters',
          subtitle: totalChapters > 0
              ? 'Reading $currentChapter of $totalChapters'
              : null,
        ),
        if (totalChapters <= 0)
          const Padding(
            padding: EdgeInsets.all(UiConstants.spaceXl),
            child: Text('AO3 did not report the chapter count for this work'),
          )
        else
          Flexible(
            child: ListView.builder(
              controller: _scroll ??= ScrollController(
                initialScrollOffset:
                    (currentChapter - 3).clamp(0, totalChapters) * _extent,
              ),
              itemExtent: _extent,
              itemCount: totalChapters,
              itemBuilder: (context, index) {
                final number = index + 1;
                return ListTile(
                  selected: number == currentChapter,
                  leading: CircleAvatar(
                    backgroundColor: number == currentChapter
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.surfaceContainer,
                    foregroundColor: number == currentChapter
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('$number'),
                      ),
                    ),
                  ),
                  trailing: number == currentChapter
                      ? const Icon(Icons.menu_book_rounded)
                      : null,
                  title: Text('Chapter $number'),
                  onTap: () => onSelect(number),
                );
              },
            ),
          ),
      ],
    );
  }
}
