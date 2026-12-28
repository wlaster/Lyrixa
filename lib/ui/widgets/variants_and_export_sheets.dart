import 'package:flutter/material.dart';

import '../../models/poem_document.dart';
import '../../poetry/russian_stress_lexicon.dart';
import '../../services/export_import_service.dart';

class VariantsSheet extends StatefulWidget {
  const VariantsSheet({
    super.key,
    required this.document,
    required this.onSaveNewVariant,
    required this.onRestoreVariant,
    required this.onDeleteVariant,
  });

  final PoemDocument document;
  final ValueChanged<String> onSaveNewVariant;
  final ValueChanged<PoemVariantSnapshot> onRestoreVariant;
  final ValueChanged<String> onDeleteVariant;

  @override
  State<VariantsSheet> createState() => _VariantsSheetState();
}

class _VariantsSheetState extends State<VariantsSheet> {
  final TextEditingController _labelController = TextEditingController();

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final variants = widget.document.variants;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.history_edu, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'История вариантов текста / строф',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              'Сохраняйте черновые варианты куплетов или стихотворения, чтобы свободно экспериментировать и переключаться между редакциями.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _labelController,
                    decoration: InputDecoration(
                      hintText:
                          'Название (напр. Вариант ${variants.length + 1})',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () {
                    final raw = _labelController.text.trim();
                    final label = raw.isEmpty
                        ? 'Вариант ${variants.length + 1}'
                        : raw;
                    widget.onSaveNewVariant(label);
                    _labelController.clear();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: const Text('Сохранить'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (variants.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Пока нет сохранённых вариантов для этого произведения.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: variants.length,
                  itemBuilder: (context, idx) {
                    final v = variants[idx];
                    final cleanPreview =
                        RussianStressLexicon.stripAccents(v.content).trim();
                    final lineCount = cleanPreview.isEmpty
                        ? 0
                        : cleanPreview.split('\n').length;
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      color: cs.surfaceContainerLow,
                      child: ListTile(
                        title: Text(
                          v.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '$lineCount стр. • ${cleanPreview.replaceAll('\n', ' / ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            FilledButton.tonal(
                              onPressed: () {
                                widget.onRestoreVariant(v);
                                Navigator.of(context).pop();
                              },
                              child: const Text('Загрузить'),
                            ),
                            IconButton(
                              tooltip: 'Удалить вариант',
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () {
                                widget.onDeleteVariant(v.id);
                                Navigator.of(context).pop();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ExportSheet extends StatefulWidget {
  const ExportSheet({
    super.key,
    required this.activeDoc,
    required this.allActiveDocs,
  });

  final PoemDocument activeDoc;
  final List<PoemDocument> allActiveDocs;

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  ExportFileFormat _format = ExportFileFormat.pdf;
  bool _exportWholeLibrary = false;
  bool _includeTheorySummary = true;
  bool _preserveAccents = false;
  bool _busy = false;

  Future<void> _runExport({required bool shareInsteadOfSave}) async {
    setState(() => _busy = true);
    try {
      final docs = _exportWholeLibrary ||
              _format == ExportFileFormat.backupJson
          ? widget.allActiveDocs
          : <PoemDocument>[widget.activeDoc];
      final baseName = _exportWholeLibrary ||
              _format == ExportFileFormat.backupJson
          ? 'Lyrixa_Studio_Сборник'
          : (widget.activeDoc.title.trim().isEmpty
              ? 'Стихотворение'
              : widget.activeDoc.title.trim());

      final bytes = await ExportImportService.buildExportBytes(
        docs: docs,
        format: _format,
        preserveAccents: _preserveAccents,
        includeTheorySummary: _includeTheorySummary,
      );

      if (shareInsteadOfSave) {
        await ExportImportService.shareExportedFile(
          bytes: bytes,
          suggestedBaseName: baseName,
          format: _format,
        );
        if (mounted) Navigator.of(context).pop();
      } else {
        final savedPath = await ExportImportService.saveToDeviceFile(
          bytes: bytes,
          suggestedBaseName: baseName,
          format: _format,
        );
        if (mounted && savedPath != null) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Файл сохранён: $savedPath'),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка экспорта: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.ios_share_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Экспорт и сохранение файлов',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ExportFileFormat.values.map((fmt) {
                return ChoiceChip(
                  label: Text(fmt.label),
                  selected: _format == fmt,
                  onSelected: (_) => setState(() => _format = fmt),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            if (_format != ExportFileFormat.backupJson) ...<Widget>[
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  'Экспортировать весь сборник (${widget.allActiveDocs.length} произв.)',
                ),
                subtitle: const Text(
                  'Выключите, чтобы сохранить только текущее открытое произведение',
                ),
                value: _exportWholeLibrary,
                onChanged: (v) => setState(() => _exportWholeLibrary = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Включить паспорт размера и рифмовки'),
                value: _includeTheorySummary,
                onChanged: (v) => setState(() => _includeTheorySummary = v),
              ),
              if (_format != ExportFileFormat.pdf)
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Сохранить знаки ударения (а́)'),
                  value: _preserveAccents,
                  onChanged: (v) => setState(() => _preserveAccents = v),
                ),
            ],
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _busy ? null : () => _runExport(shareInsteadOfSave: true),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Поделиться'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _runExport(shareInsteadOfSave: false),
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_alt_rounded, size: 18),
                    label: const Text('Сохранить в файл'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
