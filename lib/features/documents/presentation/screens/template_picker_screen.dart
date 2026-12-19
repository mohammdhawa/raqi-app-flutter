import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../data/documents_repository.dart';
import '../../domain/document_template.dart';
import 'generated_document_form_screen.dart';

// ═══════════════════════════════════════════════════════════════════════
//  TEMPLATE PICKER SCREEN
// ═══════════════════════════════════════════════════════════════════════

class TemplatePickerScreen extends ConsumerStatefulWidget {
  const TemplatePickerScreen({super.key});

  @override
  ConsumerState<TemplatePickerScreen> createState() =>
      _TemplatePickerScreenState();
}

class _TemplatePickerScreenState extends ConsumerState<TemplatePickerScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  List<DocumentTemplate> _templates = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _error;
  int _currentPage = 1;
  int _lastPage = 1;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadTemplates(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (value != _searchQuery) {
        setState(() => _searchQuery = value);
        _loadTemplates(reset: true);
      }
    });
  }

  Future<void> _loadTemplates({bool reset = false}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _error = null;
        _templates = [];
        _currentPage = 1;
        _lastPage = 1;
      });
    }
    try {
      final repo = ref.read(documentsRepositoryProvider);
      final result = await repo.fetchTemplates(
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        page: _currentPage,
      );
      if (!mounted) return;
      setState(() {
        _templates =
            reset ? result.templates : [..._templates, ...result.templates];
        _currentPage = result.currentPage;
        _lastPage = result.lastPage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر تحميل القوالب. حاول مرة أخرى.';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || _isLoading || _currentPage >= _lastPage) return;
    setState(() => _isLoadingMore = true);
    try {
      final repo = ref.read(documentsRepositoryProvider);
      final result = await repo.fetchTemplates(
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        page: _currentPage + 1,
      );
      if (!mounted) return;
      setState(() {
        _templates = [..._templates, ...result.templates];
        _currentPage = result.currentPage;
        _lastPage = result.lastPage;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  void _onTemplateTap(DocumentTemplate template) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GeneratedDocumentFormScreen(template: template),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SunaaPushedPage(
      context: 'إنشاء من قالب',
      title: 'اختر قالب المستند',
      subtitle: 'اختر النموذج الذي تريد تعبئته.',
      controller: _scrollController,
      slivers: [
        SunaaSliverPad(
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SunaaSearchField(
                fieldKey: const ValueKey('templates-search'),
                hint: 'ابحث عن قالب...',
                controller: _searchController,
                onChanged: _onSearchChanged,
              ),
            ),
          ),
        ),
        ..._bodySlivers(),
      ],
    );
  }

  List<Widget> _bodySlivers() {
    if (_isLoading) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          ),
        ),
      ];
    }
    if (_error != null) {
      return [
        SliverPadding(
          padding: const EdgeInsets.only(top: 36),
          sliver: SliverToBoxAdapter(
            child: SunaaCentreState(
              icon: Icons.cloud_off_outlined,
              title: 'تعذّر التحميل',
              message: _error!,
              tint: SunaaTint.rose,
              action: SunaaButton.outline(
                label: 'إعادة المحاولة',
                icon: Icons.refresh,
                onPressed: () => _loadTemplates(reset: true),
              ),
            ),
          ),
        ),
      ];
    }
    if (_templates.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.only(top: 36),
          sliver: SliverToBoxAdapter(
            child: SunaaCentreState(
              icon: Icons.description_outlined,
              title:
                  _searchQuery.isNotEmpty ? 'لا توجد نتائج' : 'لا توجد قوالب',
              message: _searchQuery.isNotEmpty
                  ? 'لا توجد نتائج لـ "$_searchQuery"'
                  : 'لا توجد قوالب متاحة حالياً، أو أن إنشاء المستندات من '
                      'القوالب متوقف مؤقتاً.\nيمكنك إنشاء مستند برفع ملف.',
              tint: SunaaTint.sage,
              compact: true,
            ),
          ),
        ),
      ];
    }
    return [
      SunaaSliverPad(
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SunaaSubhead('القوالب المتاحة', top: 20),
              SunaaCardList(
                children: [
                  for (final t in _templates)
                    _TemplateRow(
                      key: ValueKey('template-${t.id}'),
                      template: t,
                      onTap: () => _onTemplateTap(t),
                    ),
                ],
              ),
              if (_isLoadingMore)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({required this.template, required this.onTap, super.key});
  final DocumentTemplate template;
  final VoidCallback onTap;

  (IconData, SunaaTint) get _look => switch (template.type) {
        'purchase_request' => (Icons.receipt_long_outlined, SunaaTint.sage),
        'leave_request' => (Icons.event_outlined, SunaaTint.wheat),
        'internal_memo' => (Icons.mail_outline_rounded, SunaaTint.sky),
        _ => (Icons.description_outlined, SunaaTint.sky),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, tint) = _look;
    final desc = template.description;
    return SunaaRow(
      title: template.name,
      subtitle: desc != null && desc.isNotEmpty
          ? desc
          : '${template.fieldsSchema.length} حقل',
      leading: SunaaRowIcon(icon, tint: tint),
      trailing: const SunaaChevron(),
      onTap: onTap,
      minHeight: 60,
    );
  }
}
