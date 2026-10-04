import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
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
  });

  final int workId;
  final int initialChapter;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  final ScrollController _scrollCtrl = ScrollController();

  /// Controles visibles: se ocultan solos tras unos segundos de lectura.
  bool _showChrome = true;
  Timer? _hideChromeTimer;

  /// Capítulo para el que ya se restauró la posición, para no saltar dos veces.
  int? _restoredForChapter;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _hideChromeTimer?.cancel();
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
    if (!mounted) return;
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

    _hideChromeTimer?.cancel();

    final notifier = ref.read(readerProvider(widget.workId).notifier);
    notifier.reportScrollPosition(position.pixels);

    // Llegar al final del capítulo cuenta como haberlo terminado.
    if (position.pixels >= position.maxScrollExtent - UiConstants.spaceXl) {
      unawaited(notifier.markChapterFinished());
    }

    // Los controles vuelven a verse al desplazar; el temporizador los oculta
    // solos después para no estorbar la lectura.
    if (!_showChrome) setState(() => _showChrome = true);
    _scheduleHideChrome();
  }

  void _scheduleHideChrome() {
    _hideChromeTimer?.cancel();
    _hideChromeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showChrome = false);
    });
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
    if (_showChrome) _scheduleHideChrome();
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
    final offset = ref
        .read(readerProvider(widget.workId).notifier)
        .positionToRestore;
    if (offset == null || _restoredForChapter == state.currentChapter) return;
    // Sin capítulo en pantalla (skeleton o error) todavía no hay nada que
    // restaurar: el build posterior, con el ListView ya montado, lo hará.
    if (state.currentEntity == null) return;

    _restoredForChapter = state.currentChapter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      // El extent real puede diferir del guardado (fuente, interlineado...):
      // se recorta al máximo en vez de descartar la restauración.
      final target = offset
          .clamp(0.0, _scrollCtrl.position.maxScrollExtent)
          .toDouble();
      _scrollCtrl.jumpTo(target);
      context.showSnackBar('Resumed where you left off');
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readerProvider(widget.workId));
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? const SettingsEntity();
    final translationState = ref.watch(chapterTranslationProvider(widget.workId));
    final notifier = ref.read(readerProvider(widget.workId).notifier);
    final paper = _paperFor(context, settings);

    // Un cambio de idioma o de proveedor llega por los ajustes, sin pasar por el
    // lector: se escucha aquí para volver a pedir la traducción al momento.
    ref.listen<AsyncValue<SettingsEntity>>(settingsProvider, (previous, next) {
      final after = next.valueOrNull;
      if (after == null) return;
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
    ref.listen<ReaderState>(readerProvider(widget.workId), (previous, next) {
      if (previous?.currentChapter != next.currentChapter) _syncTranslation();
    });

    _maybeRestorePosition(state);
    _applySystemUi(settings);

    final chapter = state.currentEntity;
    final translation = translationState.translationFor(state.currentChapter);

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
          onTap: _toggleChrome,
          child: Stack(
            children: [
              Column(
                children: [
                  if (_showChrome)
                    _ReaderTopBar(
                          state: state,
                          paper: paper,
                          onClose: () => context.pop(),
                          onSettings: () => ReaderSettingsSheet.show(context),
                          onChapters: () => _showChapterList(state),
                          onTranslate: () => _showTranslation(state),
                        )
                        .animate()
                        .fadeIn(duration: UiConstants.fastAnimationDuration)
                        .slideY(begin: -0.6, curve: Curves.easeOut),
                  Expanded(
                    key: const ValueKey('reader-content'),
                    child: _buildContent(
                      state,
                      settings,
                      paper,
                      notifier,
                      // El capítulo traducido sustituye al original sólo si
                      // existe: mientras llega, o si falla, se lee en su
                      // idioma, que siempre es mejor que un hueco.
                      translation?.html ?? chapter?.text ?? '',
                      translation: translation,
                      isTranslating: translationState.isTranslating(
                        state.currentChapter,
                      ),
                      translationError:
                          translationState.errorChapter == state.currentChapter
                              ? translationState.error
                              : null,
                      onRetryTranslation: () => unawaited(
                        ref
                            .read(chapterTranslationProvider(widget.workId).notifier)
                            .retranslate(
                              chapterNumber: state.currentChapter,
                              html: chapter?.text,
                            ),
                      ),
                      onOpenTranslation: () => _showTranslation(state),
                    ),
                  ),
                  if (_showChrome)
                    _ReaderBottomBar(
                          state: state,
                          settings: settings,
                          paper: paper,
                        )
                        .animate()
                        .fadeIn(duration: UiConstants.fastAnimationDuration)
                        .slideY(begin: 0.6, curve: Curves.easeOut),
                ],
              ),
              // Zonas de cambio de capítulo en los bordes: se muestran con el
              // texto de Ajustes, porque se pueden desactivar.
              if (!_showChrome && settings.readerTapToScroll) ...[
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

    return ListView(
      controller: _scrollCtrl,
      padding: EdgeInsets.symmetric(
        horizontal: settings.readerMargin,
        vertical: UiConstants.spaceLg,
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
                Text(
                  state.currentTitle,
                  style: ReaderTypography.chapterTitle(
                    fontSize: settings.readerFontSize * 1.35,
                    fontFamily: ReaderFonts.familyFor(
                      settings.readerFontFamily,
                    ),
                    color: paper.text,
                    textScale: textScale,
                  ),
                ),
                const SizedBox(height: UiConstants.spaceSm),
                Text(
                  'Chapter ${state.currentChapter}'
                  '${state.totalChapters > 0 ? ' of ${state.totalChapters}' : ''}'
                  '${wordCount > 0 ? ' · ${TextUtils.readingTime(wordCount)}' : ''}',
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
                Html(
                  data: text,
                  style: {
                    'body': Style(
                      fontSize: FontSize(settings.readerFontSize * textScale),
                      lineHeight: LineHeight(settings.readerLineHeight),
                      color: paper.text,
                      fontFamily: ReaderFonts.familyFor(
                        settings.readerFontFamily,
                      ),
                      margin: Margins.zero,
                      padding: HtmlPaddings.zero,
                    ),
                    'p': Style(
                      margin: Margins.only(bottom: settings.readerFontSize),
                    ),
                    'blockquote': Style(
                      padding: HtmlPaddings(
                        left: HtmlPadding(UiConstants.spaceMd),
                      ),
                      color: paper.mutedText,
                    ),
                  },
                ),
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

  void _showTranslation(ReaderState state) {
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
    required this.onClose,
    required this.onSettings,
    required this.onChapters,
    required this.onTranslate,
  });

  final ReaderState state;
  final ReaderPaper paper;
  final VoidCallback onClose;
  final VoidCallback onSettings;
  final VoidCallback onChapters;
  final VoidCallback onTranslate;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: paper.background,
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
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
              child: Text(
                state.workTitle ?? 'Reader',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: paper.mutedText, fontSize: 14),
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
          ],
        ),
      ),
    );
  }
}

/// Barra inferior: progreso de la obra y tiempo restante real del capítulo.
class _ReaderBottomBar extends StatelessWidget {
  const _ReaderBottomBar({
    required this.state,
    required this.settings,
    required this.paper,
  });

  final ReaderState state;
  final SettingsEntity settings;
  final ReaderPaper paper;

  @override
  Widget build(BuildContext context) {
    final progress = state.totalChapters > 0
        ? (state.currentChapter / state.totalChapters).clamp(0.0, 1.0)
        : 0.0;
    final words = state.currentWordCount;

    return Container(
      color: paper.background,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: progress,
              minHeight: 2,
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
                    '${state.currentChapter}/${state.totalChapters > 0 ? state.totalChapters : '?'}',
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
            padding: const EdgeInsets.symmetric(horizontal: UiConstants.spaceSm),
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
            Icon(icon, size: UiConstants.smallIconSize, color: iconColor ?? paper.mutedText),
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

/// Lista de capítulos del lector.
class ChapterListSheet extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeader(title: 'Chapters'),
        if (totalChapters <= 0)
          const Padding(
            padding: EdgeInsets.all(UiConstants.spaceXl),
            child: Text('AO3 did not report the chapter count for this work'),
          )
        else
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: totalChapters,
              itemBuilder: (context, index) {
                final number = index + 1;
                return ListTile(
                  selected: number == currentChapter,
                  leading: CircleAvatar(child: Text('$number')),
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
