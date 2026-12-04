import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/artifact.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../museum_map/application/map_controller.dart';
import '../data/admin_repository.dart';
import 'admin_screens.dart';

class AdminArtifactEditor extends ConsumerStatefulWidget {
  const AdminArtifactEditor({super.key, this.artifactId});
  final String? artifactId;

  @override
  ConsumerState<AdminArtifactEditor> createState() => _AdminArtifactEditorState();
}

class _AdminArtifactEditorState extends ConsumerState<AdminArtifactEditor> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String _category = 'pharaohs';
  VerificationStatus _verification = VerificationStatus.unverified;
  bool _featured = false;
  String? _hallId;
  bool _locationVerified = false;
  bool _saving = false;
  bool _exists = false;
  String? _uploading;

  static const _fields = [
    'id', 'name_en', 'name_ar', 'period_en', 'period_ar', 'summary_en', 'summary_ar', 'description_en', 'description_ar',
    'discovery_en', 'discovery_ar', 'location_en', 'location_ar', 'source_url', 'qr_code', 'sort_order', 'transcript_en', 'transcript_ar',
  ];
  static final _idPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,79}$');

  TextEditingController c(String k) => _c.putIfAbsent(k, TextEditingController.new);

  @override
  void initState() {
    super.initState();
    for (final f in _fields) {
      c(f);
    }
    final a = widget.artifactId == null ? null : ref.read(catalogProvider).byId(widget.artifactId!);
    if (a != null) {
      _exists = true;
      final row = a.toRow();
      for (final f in _fields) {
        final v = row[f];
        if (v != null) c(f).text = '$v';
      }
      c('transcript_en').text = a.audioFor(AppLocale.en)?.transcript ?? '';
      c('transcript_ar').text = a.audioFor(AppLocale.ar)?.transcript ?? '';
      _category = a.categoryId;
      _verification = a.verification;
      _featured = a.featured;
      _hallId = a.hallId;
      _locationVerified = a.locationVerified;
    } else {
      c('sort_order').text = '100';
      c('discovery_en').text = 'Not verified';
      c('discovery_ar').text = 'غير موثق';
      c('location_en').text = 'Not verified';
      c('location_ar').text = 'غير موثق';
    }
  }

  @override
  void dispose() {
    for (final ctrl in _c.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  String _t(String k) => c(k).text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = AppStrings.of(context);
    setState(() => _saving = true);
    final repo = ref.read(adminRepositoryProvider);
    final id = _t('id');
    try {
      await repo.saveArtifact({
        'id': id,
        'name_en': _t('name_en'),
        'name_ar': _t('name_ar'),
        'category_id': _category,
        'period_en': _t('period_en'),
        'period_ar': _t('period_ar'),
        'summary_en': _t('summary_en'),
        'summary_ar': _t('summary_ar'),
        'description_en': _t('description_en'),
        'description_ar': _t('description_ar'),
        'discovery_en': _t('discovery_en'),
        'discovery_ar': _t('discovery_ar'),
        'location_en': _t('location_en'),
        'location_ar': _t('location_ar'),
        'source_url': _t('source_url').isEmpty ? null : _t('source_url'),
        'qr_code': _t('qr_code').isEmpty ? null : _t('qr_code').toUpperCase(),
        'sort_order': int.tryParse(_t('sort_order')) ?? 100,
        'verification_status': _verification.name,
        'is_demo': _verification != VerificationStatus.verified,
        'featured': _featured,
      });
      await repo.saveLocation(artifactId: id, hallId: _hallId, verified: _locationVerified);
      for (final lang in const ['en', 'ar']) {
        final text = _t('transcript_$lang');
        if (text.isNotEmpty) await repo.saveTranscript(artifactId: id, language: lang, transcript: text);
      }
      await ref.read(catalogControllerProvider.notifier).refresh();
      if (!mounted) return;
      setState(() => _exists = true);
      showMessage(context, s.saved);
    } on Object catch (e) {
      if (mounted) showMessage(context, s.failureOf(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _upload(String kind) async {
    final s = AppStrings.of(context);
    final id = _t('id');
    if (!_exists) return showMessage(context, s.required, error: true);
    final (type, exts) = switch (kind) {
      'image' => (FileType.image, null),
      'model' => (FileType.custom, ['glb']),
      _ => (FileType.custom, ['mp3', 'm4a', 'aac', 'ogg']),
    };
    final picked = await FilePicker.pickFiles(type: type, allowedExtensions: exts);
    final file = picked.firstOrNull;
    if (file == null) return;
    final bytes = await file.xFile.readAsBytes();
    setState(() => _uploading = kind);
    final repo = ref.read(adminRepositoryProvider);
    try {
      // The API checks the real file type (magic bytes) and size, stores it and links it.
      await repo.uploadArtifactFile(artifactId: id, kind: kind, bytes: bytes, filename: file.name);
      await ref.read(catalogControllerProvider.notifier).refresh();
      if (mounted) showMessage(context, s.uploaded);
    } on Object catch (e) {
      if (mounted) showMessage(context, s.failureOf(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _delete() async {
    final s = AppStrings.of(context);
    if (!await confirmDialog(context, '${s.delete} ${_t('id')}?') || !mounted) return;
    await runAdminAction(context, () async {
      await ref.read(adminRepositoryProvider).deleteArtifact(_t('id'));
      await ref.read(catalogControllerProvider.notifier).refresh();
    });
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final halls = ref.watch(mapControllerProvider).data.halls;
    String? req(String? v) => (v == null || v.trim().isEmpty) ? s.required : null;

    Widget field(String key, String label, {bool rtl = false, int lines = 1, String? Function(String?)? validator, bool enabled = true}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            controller: c(key),
            enabled: enabled,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 4,
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            decoration: InputDecoration(labelText: label, alignLabelWithHint: lines > 1),
            validator: validator,
          ),
        );

    Widget pair(String key, String labelEn, String labelAr, {int lines = 1, bool required = false}) => LayoutBuilder(builder: (context, cons) {
          final en = field('${key}_en', labelEn, lines: lines, validator: required ? req : null);
          final ar = field('${key}_ar', labelAr, rtl: true, lines: lines, validator: required ? req : null);
          return cons.maxWidth > 640
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: en), const SizedBox(width: 12), Expanded(child: ar)])
              : Column(children: [en, ar]);
        });

    Widget uploadButton(String kind, String label, IconData icon) => OutlinedButton.icon(
          onPressed: _uploading != null || !_exists ? null : () => _upload(kind),
          icon: _uploading == kind ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(icon),
          label: Text(label),
        );

    return AdminScaffold(
      title: widget.artifactId == null ? s.newArtifact : s.edit,
      actions: [if (_exists) IconButton(tooltip: s.delete, onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded))],
      body: Form(
        key: _form,
        child: ReadableWidth(
          maxWidth: 960,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              field('id', s.artifactId, enabled: widget.artifactId == null, validator: (v) => _idPattern.hasMatch(v?.trim() ?? '') ? null : s.invalidId),
              pair('name', s.nameEn, s.nameAr, required: true),
              DropdownButtonFormField<String>(
                initialValue: catalog.categories.any((x) => x.id == _category) ? _category : catalog.categories.first.id,
                decoration: InputDecoration(labelText: s.category),
                items: [for (final cat in catalog.categories) DropdownMenuItem(value: cat.id, child: Text(cat.name(s)))],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 12),
              Text(s.verificationStatus, style: context.text.titleSmall),
              const SizedBox(height: 6),
              SegmentedButton<VerificationStatus>(
                segments: [
                  ButtonSegment(value: VerificationStatus.verified, label: Text(s.verified)),
                  ButtonSegment(value: VerificationStatus.unverified, label: Text(s.unverified)),
                  ButtonSegment(value: VerificationStatus.illustrative, label: Text(s.illustrative)),
                ],
                selected: {_verification},
                onSelectionChanged: (v) => setState(() => _verification = v.first),
              ),
              SwitchListTile(contentPadding: EdgeInsets.zero, value: _featured, onChanged: (v) => setState(() => _featured = v), title: Text(s.featuredToggle)),
              pair('period', s.periodEn, s.periodAr, required: true),
              pair('summary', s.summaryEn, s.summaryAr, lines: 2, required: true),
              pair('description', s.descriptionEn, s.descriptionAr, lines: 4, required: true),
              pair('discovery', s.discoveryEn, s.discoveryAr),
              pair('location', s.locationEn, s.locationAr),
              field('source_url', s.sourceUrl, validator: (v) => (v == null || v.trim().isEmpty || (Uri.tryParse(v.trim())?.scheme == 'https')) ? null : 'https://…'),
              field('qr_code', s.qrCodeField),
              field('sort_order', '#'),
              const Divider(height: 32),
              DropdownButtonFormField<String?>(
                initialValue: halls.any((h) => h.id == _hallId) ? _hallId : null,
                decoration: InputDecoration(labelText: s.assignHall),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(s.noLocationRecorded)),
                  for (final h in halls) DropdownMenuItem<String?>(value: h.id, child: Text(h.name(s))),
                ],
                onChanged: (v) => setState(() => _hallId = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _locationVerified,
                onChanged: _hallId == null ? null : (v) => setState(() => _locationVerified = v),
                title: Text(s.locationVerified),
              ),
              const Divider(height: 32),
              pair('transcript', s.transcriptEn, s.transcriptAr, lines: 4),
              const SizedBox(height: 8),
              if (!_exists) NoticeBanner(message: '${s.save} → ${s.uploadImage}', icon: Icons.info_outline_rounded),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                uploadButton('image', s.uploadImage, Icons.image_outlined),
                uploadButton('audio_ar', s.uploadAudioAr, Icons.audiotrack_outlined),
                uploadButton('audio_en', s.uploadAudioEn, Icons.audiotrack_outlined),
                uploadButton('model', s.upload3d, Icons.view_in_ar_outlined),
              ]),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_rounded),
                label: Text(s.save),
              ),
              const SizedBox(height: 8),
              Text('${s.verificationStatus}: ${switch (_verification) {
                VerificationStatus.verified => s.verifiedExplain,
                VerificationStatus.unverified => s.unverifiedExplain,
                VerificationStatus.illustrative => s.illustrativeExplain,
              }}', style: context.text.bodySmall?.copyWith(color: context.palette.gold)),
            ],
          ),
        ),
      ),
    );
  }
}
