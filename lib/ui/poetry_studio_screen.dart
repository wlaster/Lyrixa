import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/poem_document.dart';
import '../poetry/chord_transposer.dart';
import '../poetry/poetry_analyzer.dart';
import '../poetry/russian_stress_lexicon.dart';
import '../services/copy_formatter.dart';
import '../services/export_import_service.dart';
import '../services/poem_storage.dart';
import '../services/songwriter_audio_service.dart';
import 'widgets/prosody_breakdown_panel.dart';
import 'widgets/rhyme_finder_panel.dart';
import 'widgets/songwriter_bar.dart';
import 'widgets/synonym_finder_panel.dart';
import 'widgets/theory_guide_panel.dart';
import 'widgets/theory_settings_panel.dart';
import 'widgets/variants_and_export_sheets.dart';

enum _ScreenTier {
  compact, // < 680px: Android smartphones & narrow windows -> 4-tab thumb-friendly Bottom NavigationBar
  medium, // 680..1119px: Tablets & half-screen windows -> Drawer Library + Split Editor & Inspector
  expanded, // >= 1120px: Desktop monitors -> 3-column Studio with collapsible panels
}

class PoetryStudioScreen extends StatefulWidget {
  const PoetryStudioScreen({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.initialDocuments,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final List<PoemDocument>? initialDocuments;

  @override
  State<PoetryStudioScreen> createState() => _PoetryStudioScreenState();
}

class _PoetryStudioScreenState extends State<PoetryStudioScreen>
    with TickerProviderStateMixin {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _editorController = TextEditingController();
  final FocusNode _editorFocusNode = FocusNode();
  final SongwriterAudioService _audioService = SongwriterAudioService();

  /// Desktop/tablet 5-tab inspector: 0=Разбор, 1=Рифмы, 2=Синонимы, 3=Теория, 4=Справка
  late final TabController _desktopInspectorTabController;
  /// Mobile "Словари и Теория" 4-tab panel: 0=Рифмы, 1=Синонимы, 2=Теория, 3=Справка
  late final TabController _mobileToolsTabController;

  List<PoemDocument> _documents = <PoemDocument>[];
  String _selectedDocId = '';
  WorkKind? _libraryFilter;
  bool _viewingTrash = false;

  String _rhymeQueryWord = '';
  String _synonymQueryWord = '';
  bool _isLoading = true;
  Timer? _saveDebounce;

  // Adaptive UI state
  /// Compact Android bottom nav: 0 = Тетрадь, 1 = Редактор, 2 = Разбор, 3 = Словари
  int _compactSectionIndex = 1;
  bool _showLibraryOnDesktop = true;
  bool _showInspectorOnMediumOrDesktop = true;
  bool _showSongToolsInPoemMode = false;
  bool? _manualLineGutterOverride;
  double _editorFontSize = 17.0;

  static const List<String> _songTags = <String>[
    '[Куплет 1]',
    '[Куплет 2]',
    '[Предприпев]',
    '[Припев]',
    '[Бридж]',
    '[Аутро]',
  ];

  List<PoemDocument> get _activeDocs =>
      _documents.where((d) => !d.isTrashed).toList(growable: false);

  List<PoemDocument> get _trashedDocs =>
      _documents.where((d) => d.isTrashed).toList(growable: false);

  int get _selectedDocIndex {
    final idx = _documents.indexWhere((d) => d.id == _selectedDocId && !d.isTrashed);
    if (idx >= 0) return idx;
    final firstActive = _documents.indexWhere((d) => !d.isTrashed);
    return firstActive >= 0 ? firstActive : 0;
  }

  PoemDocument get _activeDoc => _documents[_selectedDocIndex];

  @override
  void initState() {
    super.initState();
    _desktopInspectorTabController = TabController(length: 5, vsync: this);
    _mobileToolsTabController = TabController(length: 4, vsync: this);
    _initLibraryAndDictionaries();
  }

  Future<void> _initLibraryAndDictionaries() async {
    final loaded =
        widget.initialDocuments ?? await PoemStorage.loadDocuments();
    if (!mounted) return;

    final list = List<PoemDocument>.from(loaded);
    if (list.every((d) => d.isTrashed)) {
      list.insertAll(0, PoemStorage.createStarterDocuments());
    }
    final firstActive = list.firstWhere((d) => !d.isTrashed);

    setState(() {
      _documents = list;
      _selectedDocId = firstActive.id;
      _isLoading = false;
      _syncControllersFromActiveDoc();
    });

    // Load 135,000+ offline stressed wordforms & 23,685 synonym headwords asynchronously
    unawaited(
      RussianStressLexicon.ensureAssetDictionariesLoaded().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _syncControllersFromActiveDoc() {
    if (_documents.isEmpty) return;
    final doc = _activeDoc;
    _selectedDocId = doc.id;
    _titleController.text = doc.title;
    _editorController.text = doc.content;
    _audioService.setBackingTrack(doc.backingTrackPath);
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _titleController.dispose();
    _editorController.dispose();
    _editorFocusNode.dispose();
    _desktopInspectorTabController.dispose();
    _mobileToolsTabController.dispose();
    _audioService.dispose();
    super.dispose();
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 450), () {
      if (widget.initialDocuments == null) {
        PoemStorage.saveDocuments(_documents);
      }
    });
  }

  void _updateActiveDoc(PoemDocument updated, {bool syncEditor = false}) {
    final idx = _selectedDocIndex;
    setState(() {
      _documents[idx] = updated.copyWith(updatedAt: DateTime.now());
      _selectedDocId = _documents[idx].id;
      if (syncEditor) {
        _editorController.value = TextEditingValue(
          text: updated.content,
          selection: TextSelection.collapsed(
            offset: updated.content.length.clamp(0, updated.content.length),
          ),
        );
      }
    });
    _scheduleSave();
  }

  void _selectDocumentById(String id, {required _ScreenTier tier}) {
    final idx = _documents.indexWhere((d) => d.id == id && !d.isTrashed);
    if (idx < 0) return;
    setState(() {
      _selectedDocId = id;
      if (tier == _ScreenTier.compact) {
        _compactSectionIndex = 1;
      }
      _syncControllersFromActiveDoc();
    });
  }

  void _createNewDocument(WorkKind kind, {required _ScreenTier tier}) {
    final isSong = kind == WorkKind.song;
    final newDoc = PoemDocument(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: isSong ? 'Новая песня' : 'Новое стихотворение',
      kind: kind,
      config: isSong
          ? PoetryTargetConfig.forPreset(PoeticFormPreset.popSongStructure)
          : PoetryTargetConfig.forPreset(PoeticFormPreset.classicQuatrain),
      content: isSong ? '[Куплет 1]\n\n\n[Припев]\n' : '',
      updatedAt: DateTime.now(),
    );
    setState(() {
      _viewingTrash = false;
      _documents.insert(0, newDoc);
      _selectedDocId = newDoc.id;
      if (tier == _ScreenTier.compact) {
        _compactSectionIndex = 1;
      }
      _syncControllersFromActiveDoc();
    });
    _scheduleSave();
    _editorFocusNode.requestFocus();
  }

  void _duplicateActiveDocument() {
    final copy = _activeDoc.copyWith(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: '${_activeDoc.title} (копия)',
      updatedAt: DateTime.now(),
    );
    final idx = _selectedDocIndex;
    setState(() {
      _documents.insert(idx + 1, copy);
      _selectedDocId = copy.id;
      _syncControllersFromActiveDoc();
    });
    _scheduleSave();
  }

  /// Soft-deletes to Trash (`Корзина`), ensuring at least 1 active draft remains.
  void _moveDocumentToTrash(String id) {
    final idx = _documents.indexWhere((d) => d.id == id);
    if (idx < 0) return;

    setState(() {
      _documents[idx] = _documents[idx].copyWith(
        isTrashed: true,
        trashedAt: DateTime.now(),
      );
      if (_documents.every((d) => d.isTrashed)) {
        final blankDraft = PoemDocument(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: 'Черновик',
          content: '',
          kind: WorkKind.poem,
          config: PoetryTargetConfig.forPreset(PoeticFormPreset.classicQuatrain),
          updatedAt: DateTime.now(),
        );
        _documents.insert(0, blankDraft);
      }
      _syncControllersFromActiveDoc();
    });
    _scheduleSave();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: const Text('Произведение перемещено в корзину'),
        action: SnackBarAction(
          label: 'Отменить',
          onPressed: () => _restoreFromTrash(id),
        ),
      ),
    );
  }

  void _restoreFromTrash(String id) {
    final idx = _documents.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    setState(() {
      _documents[idx] = _documents[idx].copyWith(
        isTrashed: false,
        clearTrashedAt: true,
        updatedAt: DateTime.now(),
      );
      _selectedDocId = id;
      _viewingTrash = false;
      _syncControllersFromActiveDoc();
    });
    _scheduleSave();
  }

  void _permanentlyDeleteFromTrash(String id) {
    setState(() {
      _documents.removeWhere((d) => d.id == id);
      if (_trashedDocs.isEmpty) {
        _viewingTrash = false;
      }
    });
    _scheduleSave();
  }

  void _emptyTrash() {
    setState(() {
      _documents.removeWhere((d) => d.isTrashed);
      _viewingTrash = false;
    });
    _scheduleSave();
  }

  // --- Variants / History ---

  void _saveVariantSnapshot(String label) {
    final snap = PoemVariantSnapshot(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      label: label,
      content: _activeDoc.content,
      savedAt: DateTime.now(),
    );
    _updateActiveDoc(
      _activeDoc.copyWith(
        variants: <PoemVariantSnapshot>[snap, ..._activeDoc.variants],
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Сохранён вариант «$label»'),
      ),
    );
  }

  void _restoreVariantSnapshot(PoemVariantSnapshot snap) {
    _updateActiveDoc(
      _activeDoc.copyWith(content: snap.content),
      syncEditor: true,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Загружен вариант «${snap.label}»'),
      ),
    );
  }

  void _deleteVariantSnapshot(String variantId) {
    _updateActiveDoc(
      _activeDoc.copyWith(
        variants: _activeDoc.variants
            .where((v) => v.id != variantId)
            .toList(growable: false),
      ),
    );
  }

  void _openVariantsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VariantsSheet(
        document: _activeDoc,
        onSaveNewVariant: _saveVariantSnapshot,
        onRestoreVariant: _restoreVariantSnapshot,
        onDeleteVariant: _deleteVariantSnapshot,
      ),
    );
  }

  void _openExportSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ExportSheet(
        activeDoc: _activeDoc,
        allActiveDocs: _activeDocs,
      ),
    );
  }

  Future<void> _importDocuments({required _ScreenTier tier}) async {
    try {
      final imported = await ExportImportService.pickAndImportDocuments();
      if (imported.isEmpty || !mounted) return;
      setState(() {
        _viewingTrash = false;
        _documents.insertAll(0, imported);
        _selectedDocId = imported.first.id;
        if (tier == _ScreenTier.compact) {
          _compactSectionIndex = 1;
        }
        _syncControllersFromActiveDoc();
      });
      _scheduleSave();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Импортировано произведений: ${imported.length}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось импортировать файл: $e')),
      );
    }
  }

  // --- Copy & Text Editing Helpers ---

  Future<void> _copyPoem(
    CopyFormatMode mode,
    PoemAnalysisReport report,
  ) async {
    final formatted = CopyFormatter.format(_activeDoc, mode, report: report);
    await Clipboard.setData(ClipboardData(text: formatted));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Скопировано (${mode.label})'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _copyCurrentStanza() async {
    final text = _editorController.text;
    if (text.trim().isEmpty) return;
    final sel = _editorController.selection;
    final cursor = sel.isValid ? sel.baseOffset.clamp(0, text.length) : 0;

    final paragraphs = text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'));
    int running = 0;
    String chosen = paragraphs.first;
    for (final p in paragraphs) {
      final end = running + p.length + 2;
      if (cursor <= end) {
        chosen = p;
        break;
      }
      running = end;
    }
    final cleanStanza = RussianStressLexicon.stripAccents(chosen.trim());
    await Clipboard.setData(ClipboardData(text: cleanStanza));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Текущая строфа / куплет скопированы'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _insertStressMarkAtCursor() {
    final text = _editorController.text;
    final sel = _editorController.selection;
    if (!sel.isValid || text.isEmpty) return;
    final pos = sel.baseOffset.clamp(0, text.length);

    if (pos > 0 && text[pos - 1] == RussianStressLexicon.combiningAcute) {
      final newText = text.substring(0, pos - 1) + text.substring(pos);
      _applyEditorReplacement(newText, pos - 1);
      return;
    }

    int targetPos = -1;
    for (int i = pos - 1; i >= 0; i--) {
      final ch = text[i];
      if (ch == ' ' || ch == '\n') break;
      if (RussianStressLexicon.isVowelChar(ch.toLowerCase())) {
        targetPos = i + 1;
        break;
      }
    }
    if (targetPos < 0) return;

    if (targetPos < text.length &&
        text[targetPos] == RussianStressLexicon.combiningAcute) {
      final newText =
          text.substring(0, targetPos) + text.substring(targetPos + 1);
      _applyEditorReplacement(newText, (pos - 1).clamp(0, newText.length));
    } else {
      final newText = text.substring(0, targetPos) +
          RussianStressLexicon.combiningAcute +
          text.substring(targetPos);
      _applyEditorReplacement(newText, pos + 1);
    }
  }

  void _insertTextAtCursor(
    String snippet, {
    bool onNewLine = false,
    _ScreenTier? tier,
  }) {
    final text = _editorController.text;
    final sel = _editorController.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(0, text.length) : text.length;

    String prefix = '';
    String suffix = '';
    if (onNewLine) {
      if (start > 0 && text[start - 1] != '\n') {
        prefix = start > 1 && text[start - 2] != '\n' ? '\n\n' : '\n';
      }
      suffix = '\n';
    } else if (start > 0 &&
        text[start - 1] != ' ' &&
        text[start - 1] != '\n') {
      prefix = ' ';
    }

    final inserted = '$prefix$snippet$suffix';
    final newText = text.replaceRange(start, end, inserted);
    if (tier == _ScreenTier.compact && _compactSectionIndex != 1) {
      setState(() => _compactSectionIndex = 1);
    }
    _applyEditorReplacement(newText, start + inserted.length);
  }

  void _transposeSongChords(int semitones) {
    final transposed = ChordTransposer.transposeTextChords(
      _editorController.text,
      semitones,
    );
    if (transposed == _editorController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Строки аккордов не найдены. Добавьте аккорды (напр. Am  F  C  G) отдельной строкой над словами.',
          ),
        ),
      );
      return;
    }
    final offset = _editorController.selection.isValid
        ? _editorController.selection.baseOffset
        : transposed.length;
    _applyEditorReplacement(transposed, offset);
  }

  void _applyEditorReplacement(String newText, int newCursorOffset) {
    final clamped = newCursorOffset.clamp(0, newText.length);
    _editorController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: clamped),
    );
    _updateActiveDoc(_activeDoc.copyWith(content: newText));
    _editorFocusNode.requestFocus();
  }

  void _toggleWordStressInLine(
    int lineNumber,
    WordUnit word,
    int syllableIdxInWord,
  ) {
    final lines = _editorController.text.replaceAll('\r\n', '\n').split('\n');
    final idx = lineNumber - 1;
    if (idx < 0 || idx >= lines.length) return;
    final lineStr = lines[idx];
    if (word.startOffsetInLine < 0 || word.endOffsetInLine > lineStr.length) {
      return;
    }

    final hasExplicitOnSame = word.stressSource == StressSource.explicit &&
        word.stressedSyllableInWord == syllableIdxInWord;
    final newWord = RussianStressLexicon.applyExplicitStressToWord(
      word.rawWord,
      hasExplicitOnSame ? -1 : syllableIdxInWord,
    );

    lines[idx] = lineStr.replaceRange(
      word.startOffsetInLine,
      word.endOffsetInLine,
      newWord,
    );
    final updatedContent = lines.join('\n');
    final prevOffset = _editorController.selection.isValid
        ? _editorController.selection.baseOffset
        : updatedContent.length;
    _editorController.value = TextEditingValue(
      text: updatedContent,
      selection: TextSelection.collapsed(
        offset: prevOffset.clamp(0, updatedContent.length),
      ),
    );
    _updateActiveDoc(_activeDoc.copyWith(content: updatedContent));
  }

  String? _wordUnderCursorOrLastOnLine(PoemAnalysisReport report) {
    final text = _editorController.text;
    if (text.isEmpty) return null;
    final sel = _editorController.selection;
    if (sel.isValid) {
      if (!sel.isCollapsed) {
        final selected = RussianStressLexicon.stripAccents(
          text.substring(sel.start, sel.end),
        ).trim().toLowerCase();
        if (selected.isNotEmpty && !selected.contains(' ')) return selected;
      }
      // Check word right around cursor
      final pos = sel.baseOffset.clamp(0, text.length);
      final reg = RegExp("[A-Za-zА-Яа-яЁё\u0301]+");
      for (final m in reg.allMatches(text)) {
        if (pos >= m.start && pos <= m.end) {
          return RussianStressLexicon.stripAccents(m.group(0)!).toLowerCase();
        }
      }
    }
    return _lastWordOnCursorLine(report);
  }

  String? _lastWordOnCursorLine(PoemAnalysisReport report) {
    final text = _editorController.text;
    if (text.isEmpty || report.lines.isEmpty) return null;
    final sel = _editorController.selection;
    final cursor =
        sel.isValid ? sel.baseOffset.clamp(0, text.length) : text.length;
    final lineIdx = text.substring(0, cursor).split('\n').length - 1;
    if (lineIdx >= 0 && lineIdx < report.lines.length) {
      final w = report.lines[lineIdx].lastCleanWord;
      if (w != null && w.isNotEmpty) return w;
    }
    for (int i = report.lines.length - 1; i >= 0; i--) {
      final w = report.lines[i].lastCleanWord;
      if (w != null && w.isNotEmpty) return w;
    }
    return null;
  }

  void _navigateToRhymeSearch(String word, _ScreenTier tier) {
    setState(() => _rhymeQueryWord = word);
    if (tier == _ScreenTier.compact) {
      setState(() => _compactSectionIndex = 3);
      _mobileToolsTabController.animateTo(0);
    } else {
      if (!_showInspectorOnMediumOrDesktop) {
        setState(() => _showInspectorOnMediumOrDesktop = true);
      }
      _desktopInspectorTabController.animateTo(1);
    }
  }

  void _navigateToSynonymSearch(String word, _ScreenTier tier) {
    setState(() => _synonymQueryWord = word);
    if (tier == _ScreenTier.compact) {
      setState(() => _compactSectionIndex = 3);
      _mobileToolsTabController.animateTo(1);
    } else {
      if (!_showInspectorOnMediumOrDesktop) {
        setState(() => _showInspectorOnMediumOrDesktop = true);
      }
      _desktopInspectorTabController.animateTo(2);
    }
  }

  void _insertFormScaffold(_ScreenTier tier) {
    final scaffold = switch (_activeDoc.config.form) {
      PoeticFormPreset.haiku =>
        'Первая строка (5)\nВторая строка длинней (7)\nТретья строка (5)',
      PoeticFormPreset.limerick =>
        'Жил-был челове́к у реки́,\nЛюби́вший счита́ть маяки́,\nНо в ти́хую но́чь\nУплы́л о́н про́чь —\nТаки́е вот мы́ чудаки́!',
      PoeticFormPreset.popSongStructure =>
        '[Куплет 1]\n\n\n[Предприпев]\n\n\n[Припев]\n\n\n[Куплет 2]\n\n\n[Припев]\n\n\n[Бридж]\n',
      PoeticFormPreset.sonnet =>
        '[Катрен 1 — ABAB]\n\n\n[Катрен 2 — CDCD]\n\n\n[Катрен 3 — EFEF]\n\n\n[Замок — GG]\n',
      _ => '[Новая строфа]',
    };
    _insertTextAtCursor(scaffold, onNewLine: true, tier: tier);
  }

  static _ScreenTier _resolveTier(double width) {
    if (width < 680) return _ScreenTier.compact;
    if (width < 1120) return _ScreenTier.medium;
    return _ScreenTier.expanded;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final report =
        PoetryAnalyzer.analyze(_activeDoc.content, _activeDoc.config);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final tier = _resolveTier(width);
        final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 100;

        final double libraryWidth = (width * 0.21).clamp(255.0, 315.0);
        final double inspectorWidth = tier == _ScreenTier.expanded
            ? (width * 0.34).clamp(395.0, 490.0)
            : (width * 0.44).clamp(320.0, 410.0);

        return Scaffold(
          appBar: _buildAdaptiveAppBar(
            context,
            report: report,
            tier: tier,
            screenWidth: width,
          ),
          drawer: tier == _ScreenTier.medium
              ? Drawer(
                  width: 305,
                  child: SafeArea(
                    child: _buildLibrarySidebar(context, tier: tier),
                  ),
                )
              : null,
          body: SafeArea(
            top: false,
            child: switch (tier) {
              _ScreenTier.compact => _buildCompactMobileBody(
                  context,
                  report: report,
                  tier: tier,
                  isShortViewport: height < 480 || keyboardOpen,
                ),
              _ScreenTier.medium => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: _buildCenterEditor(
                        context,
                        report: report,
                        tier: tier,
                        isShortViewport: height < 480 || keyboardOpen,
                      ),
                    ),
                    if (_showInspectorOnMediumOrDesktop) ...<Widget>[
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: inspectorWidth,
                        child: _buildDesktopInspectorPane(
                          context,
                          report: report,
                          tier: tier,
                        ),
                      ),
                    ],
                  ],
                ),
              _ScreenTier.expanded => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_showLibraryOnDesktop) ...<Widget>[
                      SizedBox(
                        width: libraryWidth,
                        child: _buildLibrarySidebar(context, tier: tier),
                      ),
                      const VerticalDivider(width: 1),
                    ],
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1080),
                          child: _buildCenterEditor(
                            context,
                            report: report,
                            tier: tier,
                            isShortViewport: height < 480,
                          ),
                        ),
                      ),
                    ),
                    if (_showInspectorOnMediumOrDesktop) ...<Widget>[
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: inspectorWidth,
                        child: _buildDesktopInspectorPane(
                          context,
                          report: report,
                          tier: tier,
                        ),
                      ),
                    ],
                  ],
                ),
            },
          ),
          // 4-destination thumb-friendly Android bottom navigation (hides automatically when keyboard is open to maximize writing space!)
          bottomNavigationBar: (tier == _ScreenTier.compact && !keyboardOpen)
              ? NavigationBar(
                  key: const Key('compact_bottom_nav'),
                  height: 64,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  selectedIndex: _compactSectionIndex,
                  onDestinationSelected: (idx) {
                    FocusScope.of(context).unfocus();
                    setState(() => _compactSectionIndex = idx);
                  },
                  destinations: <Widget>[
                    NavigationDestination(
                      icon: Badge.count(
                        count: _activeDocs.length,
                        child: const Icon(Icons.library_books_outlined),
                      ),
                      selectedIcon: Badge.count(
                        count: _activeDocs.length,
                        child: const Icon(Icons.library_books),
                      ),
                      label: 'Тетрадь',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.edit_note_outlined),
                      selectedIcon: Icon(Icons.edit_note),
                      label: 'Редактор',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        label: Text('${report.theoryComplianceScore}%'),
                        backgroundColor: report.theoryComplianceScore >= 80
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                        child: const Icon(Icons.analytics_outlined),
                      ),
                      selectedIcon: const Icon(Icons.analytics),
                      label: 'Разбор',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.auto_fix_high_outlined),
                      selectedIcon: Icon(Icons.auto_fix_high),
                      label: 'Словари',
                    ),
                  ],
                )
              : null,
        );
      },
    );
  }

  Widget _buildCompactMobileBody(
    BuildContext context, {
    required PoemAnalysisReport report,
    required _ScreenTier tier,
    required bool isShortViewport,
  }) {
    return IndexedStack(
      index: _compactSectionIndex,
      children: <Widget>[
        _buildLibrarySidebar(context, tier: tier),
        _buildCenterEditor(
          context,
          report: report,
          tier: tier,
          isShortViewport: isShortViewport,
        ),
        ProsodyBreakdownPanel(
          report: report,
          config: _activeDoc.config,
          onToggleWordStress: _toggleWordStressInLine,
          onSearchRhymeForWord: (w) => _navigateToRhymeSearch(w, tier),
          onSearchSynonymForWord: (w) => _navigateToSynonymSearch(w, tier),
          onToggleEuphony: (v) {
            _updateActiveDoc(
              _activeDoc.copyWith(
                config: _activeDoc.config.copyWith(checkEuphony: v),
              ),
            );
          },
        ),
        _buildMobileToolsPane(context, report: report, tier: tier),
      ],
    );
  }

  Widget _buildMobileToolsPane(
    BuildContext context, {
    required PoemAnalysisReport report,
    required _ScreenTier tier,
  }) {
    return Column(
      children: <Widget>[
        TabBar(
          controller: _mobileToolsTabController,
          isScrollable: false,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: const <Widget>[
            Tab(text: 'Рифмы', icon: Icon(Icons.auto_awesome, size: 18)),
            Tab(text: 'Синонимы', icon: Icon(Icons.swap_horiz, size: 18)),
            Tab(text: 'Теория', icon: Icon(Icons.tune, size: 18)),
            Tab(text: 'Справка', icon: Icon(Icons.school_outlined, size: 18)),
          ],
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: _mobileToolsTabController,
            children: <Widget>[
              RhymeFinderPanel(
                initialQuery: _rhymeQueryWord,
                corpusText: _activeDoc.content,
                currentLineWordGetter: () => _lastWordOnCursorLine(report),
                onInsertWord: (word) =>
                    _insertTextAtCursor(word, tier: tier),
              ),
              SynonymFinderPanel(
                initialQuery: _synonymQueryWord,
                activeMeter: _activeDoc.config.meter,
                currentWordGetter: () =>
                    _wordUnderCursorOrLastOnLine(report),
                onInsertSynonym: (word) =>
                    _insertTextAtCursor(word, tier: tier),
              ),
              TheorySettingsPanel(
                kind: _activeDoc.kind,
                config: _activeDoc.config,
                onConfigChanged: (newConfig) {
                  _updateActiveDoc(_activeDoc.copyWith(config: newConfig));
                },
                onInsertFormScaffold: () => _insertFormScaffold(tier),
              ),
              const TheoryGuidePanel(),
            ],
          ),
        ),
      ],
    );
  }

  PreferredSizeWidget _buildAdaptiveAppBar(
    BuildContext context, {
    required PoemAnalysisReport report,
    required _ScreenTier tier,
    required double screenWidth,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isVeryNarrow = screenWidth < 460;

    return AppBar(
      automaticallyImplyLeading: tier == _ScreenTier.medium,
      titleSpacing: tier == _ScreenTier.medium ? 0 : 12,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (tier == _ScreenTier.expanded)
            IconButton(
              tooltip: _showLibraryOnDesktop
                  ? 'Скрыть тетрадь произведений'
                  : 'Показать тетрадь произведений',
              icon: Icon(
                _showLibraryOnDesktop
                    ? Icons.menu_open_rounded
                    : Icons.menu_rounded,
              ),
              onPressed: () {
                setState(() => _showLibraryOnDesktop = !_showLibraryOnDesktop);
              },
            ),
          Icon(Icons.auto_stories_outlined, color: cs.primary, size: 21),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              screenWidth < 350 ? 'Lyrixa' : 'Lyrixa Studio',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: isVeryNarrow
              ? FilledButton(
                  key: const Key('primary_copy_button'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(40, 36),
                  ),
                  onPressed: () => _copyPoem(CopyFormatMode.cleanText, report),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.copy_rounded, size: 16),
                      SizedBox(width: 4),
                      Text('Копия'),
                    ],
                  ),
                )
              : FilledButton.icon(
                  key: const Key('primary_copy_button'),
                  onPressed: () => _copyPoem(CopyFormatMode.cleanText, report),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Копировать'),
                ),
        ),
        IconButton(
          tooltip: 'Экспорт в PDF / TXT / MD или поделиться',
          onPressed: _openExportSheet,
          icon: const Icon(Icons.ios_share_rounded, size: 20),
        ),
        PopupMenuButton<String>(
          key: const Key('copy_options_menu'),
          tooltip: 'Меню копирования, вариантов и импорта',
          icon: const Icon(Icons.more_vert),
          onSelected: (value) {
            if (value == 'current_stanza') {
              _copyCurrentStanza();
              return;
            }
            if (value == 'variants') {
              _openVariantsSheet();
              return;
            }
            if (value == 'import') {
              _importDocuments(tier: tier);
              return;
            }
            if (value == 'toggle_theme') {
              widget.onToggleTheme();
              return;
            }
            final mode = CopyFormatMode.values.firstWhere(
              (m) => m.name == value,
              orElse: () => CopyFormatMode.cleanText,
            );
            _copyPoem(mode, report);
          },
          itemBuilder: (context) => <PopupMenuEntry<String>>[
            ...CopyFormatMode.values.map(
              (mode) => PopupMenuItem<String>(
                value: mode.name,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.content_copy, size: 18),
                  title: Text(mode.label),
                  subtitle: Text(
                    mode.description,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ),
            ),
            const PopupMenuItem<String>(
              value: 'current_stanza',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.short_text, size: 18),
                title: Text('Скопировать текущую строфу / куплет'),
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'variants',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history_edu, size: 18),
                title: Text(
                  'История вариантов (${_activeDoc.variants.length})',
                ),
              ),
            ),
            const PopupMenuItem<String>(
              value: 'import',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.file_open_outlined, size: 18),
                title: Text('Импорт из файла (.txt, .md, .json)'),
              ),
            ),
            PopupMenuItem<String>(
              value: 'toggle_theme',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  widget.isDarkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 18,
                ),
                title: Text(
                  widget.isDarkMode ? 'Светлая тема' : 'Тёмная тема',
                ),
              ),
            ),
          ],
        ),
        if (tier != _ScreenTier.compact)
          IconButton(
            tooltip: _showInspectorOnMediumOrDesktop
                ? 'Скрыть панель теории (режим фокуса)'
                : 'Показать панель теории и словарей',
            onPressed: () {
              setState(() {
                _showInspectorOnMediumOrDesktop =
                    !_showInspectorOnMediumOrDesktop;
              });
            },
            icon: Icon(
              _showInspectorOnMediumOrDesktop
                  ? Icons.vertical_split_rounded
                  : Icons.vertical_split_outlined,
            ),
          ),
        const SizedBox(width: 2),
      ],
    );
  }

  Widget _buildLibrarySidebar(
    BuildContext context, {
    required _ScreenTier tier,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final trashCount = _trashedDocs.length;

    final listToShow = _viewingTrash
        ? _trashedDocs
        : _activeDocs.where((d) {
            if (_libraryFilter == null) return true;
            return d.kind == _libraryFilter;
          }).toList(growable: false);

    return ColoredBox(
      color: cs.surfaceContainerLowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () =>
                        _createNewDocument(WorkKind.poem, tier: tier),
                    icon: const Icon(Icons.edit_note, size: 18),
                    label: const Text('Стих'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () =>
                        _createNewDocument(WorkKind.song, tier: tier),
                    icon: const Icon(Icons.music_note_outlined, size: 18),
                    label: const Text('Песня'),
                  ),
                ),
              ],
            ),
          ),
          // Import / Export / Trash row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.file_open_outlined, size: 15),
                  label: const Text('Импорт'),
                  onPressed: () => _importDocuments(tier: tier),
                ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                  label: const Text('Экспорт'),
                  onPressed: _openExportSheet,
                ),
                FilterChip(
                  visualDensity: VisualDensity.compact,
                  selected: _viewingTrash,
                  avatar: const Icon(Icons.delete_sweep_outlined, size: 16),
                  label: Text('Корзина ($trashCount)'),
                  onSelected: (v) => setState(() => _viewingTrash = v),
                ),
              ],
            ),
          ),
          if (!_viewingTrash)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: SegmentedButton<WorkKind?>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                segments: const <ButtonSegment<WorkKind?>>[
                  ButtonSegment<WorkKind?>(value: null, label: Text('Все')),
                  ButtonSegment<WorkKind?>(
                    value: WorkKind.poem,
                    label: Text('Стихи'),
                  ),
                  ButtonSegment<WorkKind?>(
                    value: WorkKind.song,
                    label: Text('Песни'),
                  ),
                ],
                selected: <WorkKind?>{_libraryFilter},
                onSelectionChanged: (s) {
                  setState(() => _libraryFilter = s.first);
                },
              ),
            )
          else if (trashCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: OutlinedButton.icon(
                onPressed: _emptyTrash,
                icon: const Icon(Icons.delete_forever, size: 18),
                label: const Text('Очистить корзину навсегда'),
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: listToShow.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        _viewingTrash
                            ? 'Корзина пуста'
                            : 'Нет произведений в выбранной категории',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: listToShow.length,
                    itemBuilder: (context, idx) {
                      final doc = listToShow[idx];
                      final isSelected =
                          !_viewingTrash && doc.id == _activeDoc.id;
                      final preview =
                          RussianStressLexicon.stripAccents(doc.content)
                              .replaceAll('\n', ' ')
                              .trim();

                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 6),
                        color: isSelected
                            ? cs.primaryContainer.withValues(alpha: 0.65)
                            : Colors.transparent,
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          leading: Icon(
                            doc.kind == WorkKind.song
                                ? Icons.music_note_rounded
                                : Icons.menu_book_rounded,
                            size: 20,
                            color:
                                isSelected ? cs.primary : cs.onSurfaceVariant,
                          ),
                          title: Text(
                            doc.title.isEmpty ? 'Без названия' : doc.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            preview.isEmpty
                                ? doc.config.meter.label
                                : '${doc.config.meter.label} • $preview',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          trailing: _viewingTrash
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    IconButton(
                                      tooltip: 'Восстановить',
                                      icon: const Icon(
                                        Icons.restore_from_trash,
                                        size: 20,
                                      ),
                                      onPressed: () =>
                                          _restoreFromTrash(doc.id),
                                    ),
                                    IconButton(
                                      tooltip: 'Удалить навсегда',
                                      icon: const Icon(
                                        Icons.delete_forever_outlined,
                                        size: 20,
                                      ),
                                      onPressed: () =>
                                          _permanentlyDeleteFromTrash(doc.id),
                                    ),
                                  ],
                                )
                              : IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 19,
                                  ),
                                  tooltip: 'В корзину',
                                  onPressed: () => _moveDocumentToTrash(doc.id),
                                ),
                          onTap: _viewingTrash
                              ? () => _restoreFromTrash(doc.id)
                              : () {
                                  _selectDocumentById(doc.id, tier: tier);
                                  if (Scaffold.maybeOf(context)?.isDrawerOpen ??
                                      false) {
                                    Navigator.of(context).pop();
                                  }
                                },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterEditor(
    BuildContext context, {
    required PoemAnalysisReport report,
    required _ScreenTier tier,
    required bool isShortViewport,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final showSongBar =
        _activeDoc.kind == WorkKind.song || _showSongToolsInPoemMode;

    return LayoutBuilder(
      builder: (context, editorBox) {
        final paneWidth = editorBox.maxWidth;
        final stackHeader = paneWidth < 500;
        final showLineGutter =
            _manualLineGutterOverride ?? (paneWidth >= 480);

        final titleField = TextField(
          key: const Key('poem_title_field'),
          controller: _titleController,
          style: (stackHeader
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.titleLarge)
              ?.copyWith(fontWeight: FontWeight.w700),
          decoration: const InputDecoration(
            hintText: 'Название стихотворения или песни…',
            border: InputBorder.none,
            isDense: true,
          ),
          onChanged: (val) {
            _updateActiveDoc(_activeDoc.copyWith(title: val));
          },
        );

        final kindAndActions = Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SegmentedButton<WorkKind>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              segments: const <ButtonSegment<WorkKind>>[
                ButtonSegment<WorkKind>(
                  value: WorkKind.poem,
                  icon: Icon(Icons.subject, size: 16),
                  label: Text('Стих'),
                ),
                ButtonSegment<WorkKind>(
                  value: WorkKind.song,
                  icon: Icon(Icons.music_note, size: 16),
                  label: Text('Песня'),
                ),
              ],
              selected: <WorkKind>{_activeDoc.kind},
              onSelectionChanged: (sel) {
                _updateActiveDoc(_activeDoc.copyWith(kind: sel.first));
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'История вариантов (${_activeDoc.variants.length})',
              onPressed: _openVariantsSheet,
              icon: Badge(
                isLabelVisible: _activeDoc.variants.isNotEmpty,
                label: Text('${_activeDoc.variants.length}'),
                child: const Icon(Icons.history_edu, size: 20),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Дублировать произведение',
              onPressed: _duplicateActiveDocument,
              icon: const Icon(
                Icons.control_point_duplicate_outlined,
                size: 20,
              ),
            ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!isShortViewport)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  stackHeader ? 12 : 16,
                  stackHeader ? 6 : 10,
                  stackHeader ? 12 : 16,
                  2,
                ),
                child: stackHeader
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          titleField,
                          const SizedBox(height: 2),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: kindAndActions,
                          ),
                        ],
                      )
                    : Row(
                        children: <Widget>[
                          Expanded(child: titleField),
                          const SizedBox(width: 8),
                          kindAndActions,
                        ],
                      ),
              ),

            // Collapsible Songwriter Studio Bar (Metronome, Minus-track, Chord Pad & Transposer)
            if (showSongBar && !isShortViewport)
              SongwriterBar(
                audioService: _audioService,
                config: _activeDoc.config,
                backingTrackPath: _activeDoc.backingTrackPath,
                onConfigChanged: (cfg) {
                  _updateActiveDoc(_activeDoc.copyWith(config: cfg));
                },
                onBackingTrackChanged: (path) {
                  if (path == null) {
                    _updateActiveDoc(
                      _activeDoc.copyWith(clearBackingTrack: true),
                    );
                  } else {
                    _updateActiveDoc(
                      _activeDoc.copyWith(backingTrackPath: path),
                    );
                  }
                },
                onInsertChord: (chord) => _insertTextAtCursor(chord),
                onTransposeChords: _transposeSongChords,
              ),

            // Thumb-friendly horizontal quick helper ribbon
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(
                horizontal: stackHeader ? 10 : 16,
                vertical: 3,
              ),
              child: Row(
                children: <Widget>[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.format_underlined, size: 16),
                    label: const Text('Ударение (а́)'),
                    onPressed: _insertStressMarkAtCursor,
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                    label: const Text('Рифма'),
                    onPressed: () {
                      final word = _lastWordOnCursorLine(report) ?? '';
                      _navigateToRhymeSearch(word, tier);
                    },
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.swap_horiz_rounded, size: 16),
                    label: const Text('Синоним'),
                    onPressed: () {
                      final word =
                          _wordUnderCursorOrLastOnLine(report) ?? '';
                      _navigateToSynonymSearch(word, tier);
                    },
                  ),
                  const SizedBox(width: 6),
                  // Quick toggle for Point 5 (Благозвучие) right on the ribbon!
                  FilterChip(
                    key: const Key('toolbar_euphony_chip'),
                    visualDensity: VisualDensity.compact,
                    selected: _activeDoc.config.checkEuphony,
                    label: const Text('Благозвучие'),
                    tooltip:
                        'Включить или выключить проверку стыков согласных и лексических повторов',
                    onSelected: (v) {
                      _updateActiveDoc(
                        _activeDoc.copyWith(
                          config: _activeDoc.config.copyWith(checkEuphony: v),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                  if (_activeDoc.kind == WorkKind.poem) ...<Widget>[
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      selected: _showSongToolsInPoemMode,
                      label: const Text('Метроном'),
                      onSelected: (v) =>
                          setState(() => _showSongToolsInPoemMode = v),
                    ),
                    const SizedBox(width: 6),
                  ],
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    selected: showLineGutter,
                    label: const Text('Слоги'),
                    onSelected: (v) {
                      setState(() => _manualLineGutterOverride = v);
                    },
                  ),
                  const SizedBox(width: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: () {
                            setState(() {
                              _editorFontSize =
                                  (_editorFontSize - 1).clamp(13.0, 24.0);
                            });
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            child: Text('A−', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: () {
                            setState(() {
                              _editorFontSize =
                                  (_editorFontSize + 1).clamp(13.0, 24.0);
                            });
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            child: Text('A+', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ..._songTags.map(
                    (tag) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(tag),
                        onPressed: () =>
                            _insertTextAtCursor(tag, onNewLine: true),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 5),

            // Main Writing Canvas + Optional Live Syllable Gutter
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: stackHeader ? 8 : 12,
                  vertical: 4,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: TextField(
                          key: const Key('poem_editor_field'),
                          controller: _editorController,
                          focusNode: _editorFocusNode,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          keyboardType: TextInputType.multiline,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontSize: _editorFontSize,
                            height: 1.65,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Пишите стихи или текст песни здесь…\n'
                                'Аккорды можно писать отдельной строкой над словами (напр. Am  F  C  G).',
                            contentPadding: EdgeInsets.all(
                              stackHeader ? 12 : 16,
                            ),
                            border: InputBorder.none,
                          ),
                          onChanged: (val) {
                            _updateActiveDoc(
                              _activeDoc.copyWith(content: val),
                            );
                          },
                        ),
                      ),
                    ),
                    if (showLineGutter) ...<Widget>[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: stackHeader ? 98 : 118,
                        child: _buildLineGutter(context, report),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Compact scrollable status bar (stays 1-line tall even when keyboard is open on Android!)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: stackHeader ? 10 : 16,
                vertical: isShortViewport ? 4 : 7,
              ),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _StatusItem(
                      icon: Icons.format_list_numbered,
                      text: 'Строк: ${report.verseLineCount}',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.view_agenda_outlined,
                      text: 'Строф: ${report.stanzas.length}',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.text_fields,
                      text: 'Слов: ${report.wordCount}',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.graphic_eq,
                      text:
                          'Слогов: ${report.totalSyllables} (~${report.averageSyllablesPerLine.toStringAsFixed(1)}/стр)',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.straighten,
                      text: 'Размер: ${report.dominantMeter.label}',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.verified_outlined,
                      text: 'Теория: ${report.theoryComplianceScore}%',
                    ),
                    const SizedBox(width: 12),
                    _StatusItem(
                      icon: Icons.timer_outlined,
                      text: _formatDuration(report.estimatedDurationSeconds),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLineGutter(BuildContext context, PoemAnalysisReport report) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final rowHeight = (_editorFontSize * 1.65).clamp(24.0, 42.0);

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        itemCount: report.lines.length,
        itemBuilder: (context, index) {
          final line = report.lines[index];
          if (line.isBlank) {
            return SizedBox(height: rowHeight);
          }
          if (line.isSectionTag) {
            return SizedBox(
              height: rowHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '§ ${line.sectionTitle ?? ""}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }
          if (line.isChordLine) {
            return SizedBox(
              height: rowHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '♪ аккорды',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.tertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }
          final dotColor = switch (line.health) {
            LineHealth.good => Colors.green,
            LineHealth.warning => Colors.orange,
            LineHealth.issue => cs.error,
            LineHealth.neutral => cs.outline,
          };
          final allHints = <String>[...line.issues, ...line.euphonyIssues];
          return Tooltip(
            message: allHints.isEmpty
                ? 'Стр. ${line.lineNumber}: ${line.scansionPattern} (${line.clauseType.label})'
                : allHints.join('\n'),
            child: SizedBox(
              height: rowHeight,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${line.syllableCount}сл·${line.clauseType.shortCode}',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  Text(
                    line.rhymeGroupLetter,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopInspectorPane(
    BuildContext context, {
    required PoemAnalysisReport report,
    required _ScreenTier tier,
  }) {
    return LayoutBuilder(
      builder: (context, paneBox) {
        final scrollableTabs = paneBox.maxWidth < 410;
        return Column(
          children: <Widget>[
            TabBar(
              controller: _desktopInspectorTabController,
              isScrollable: scrollableTabs,
              tabAlignment:
                  scrollableTabs ? TabAlignment.start : TabAlignment.fill,
              labelPadding: const EdgeInsets.symmetric(horizontal: 8),
              tabs: const <Widget>[
                Tab(text: 'Разбор', icon: Icon(Icons.graphic_eq, size: 17)),
                Tab(text: 'Рифмы', icon: Icon(Icons.auto_awesome, size: 17)),
                Tab(text: 'Синонимы', icon: Icon(Icons.swap_horiz, size: 17)),
                Tab(text: 'Теория', icon: Icon(Icons.tune, size: 17)),
                Tab(
                  text: 'Справка',
                  icon: Icon(Icons.school_outlined, size: 17),
                ),
              ],
            ),
            const Divider(height: 1),
            Expanded(
              child: TabBarView(
                controller: _desktopInspectorTabController,
                children: <Widget>[
                  ProsodyBreakdownPanel(
                    report: report,
                    config: _activeDoc.config,
                    onToggleWordStress: _toggleWordStressInLine,
                    onSearchRhymeForWord: (w) => _navigateToRhymeSearch(w, tier),
                    onSearchSynonymForWord: (w) =>
                        _navigateToSynonymSearch(w, tier),
                    onToggleEuphony: (v) {
                      _updateActiveDoc(
                        _activeDoc.copyWith(
                          config: _activeDoc.config.copyWith(checkEuphony: v),
                        ),
                      );
                    },
                  ),
                  RhymeFinderPanel(
                    initialQuery: _rhymeQueryWord,
                    corpusText: _activeDoc.content,
                    currentLineWordGetter: () => _lastWordOnCursorLine(report),
                    onInsertWord: (word) =>
                        _insertTextAtCursor(word, tier: tier),
                  ),
                  SynonymFinderPanel(
                    initialQuery: _synonymQueryWord,
                    activeMeter: _activeDoc.config.meter,
                    currentWordGetter: () =>
                        _wordUnderCursorOrLastOnLine(report),
                    onInsertSynonym: (word) =>
                        _insertTextAtCursor(word, tier: tier),
                  ),
                  TheorySettingsPanel(
                    kind: _activeDoc.kind,
                    config: _activeDoc.config,
                    onConfigChanged: (newConfig) {
                      _updateActiveDoc(_activeDoc.copyWith(config: newConfig));
                    },
                    onInsertFormScaffold: () => _insertFormScaffold(tier),
                  ),
                  const TheoryGuidePanel(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _formatDuration(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return 'Звучание: $mins:$secs';
  }
}

class _StatusItem extends StatelessWidget {
  const _StatusItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
