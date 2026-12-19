import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicShortDate;
import '../../data/documents_repository.dart';
import '../../domain/document.dart';
import '../providers/documents_list_controller.dart';

/// المستندات — the inbox and outbox, with counts, a search over the loaded
/// pages, status filters and the new-document action.
class DocumentsHomeScreen extends ConsumerStatefulWidget {
  const DocumentsHomeScreen({super.key});

  @override
  ConsumerState<DocumentsHomeScreen> createState() =>
      _DocumentsHomeScreenState();
}

class _DocumentsHomeScreenState extends ConsumerState<DocumentsHomeScreen> {
  DocumentListType _tab = DocumentListType.inbox;
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 200) {
      ref.read(documentsListProvider(_tab).notifier).loadMore();
    }
  }

  static int _count(DocumentsListState s) =>
      s.currentPage > 0 ? s.total : s.documents.length;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final inbox = ref.watch(documentsListProvider(DocumentListType.inbox));
    final sent = ref.watch(documentsListProvider(DocumentListType.sent));
    final state = _tab == DocumentListType.inbox ? inbox : sent;
    final controller = ref.read(documentsListProvider(_tab).notifier);
    final unit = user?.managedUnitName ?? user?.departmentName;

    final q = _search.text.trim().toLowerCase();
    final docs = q.isEmpty
        ? state.documents
        : state.documents.where((d) => _matches(d, q)).toList();

    final List<Widget> list;
    if (state.isRefreshing && state.documents.isEmpty ||
        state.isLoadingFirstPage) {
      list = const [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 220,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    } else if (state.error != null && state.documents.isEmpty) {
      list = [
        SliverToBoxAdapter(
          child: ErrorStateView(
            failure: state.error!,
            onRetry: controller.refresh,
          ),
        ),
      ];
    } else if (docs.isEmpty) {
      final inboxTab = _tab == DocumentListType.inbox;
      list = [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: SunaaCentreState(
              compact: true,
              icon: q.isNotEmpty
                  ? Icons.search_off_rounded
                  : inboxTab
                      ? Icons.inbox_outlined
                      : Icons.outbox_outlined,
              tint: SunaaTint.sage,
              title: q.isNotEmpty
                  ? 'لا نتائج مطابقة'
                  : inboxTab
                      ? 'لا توجد مستندات واردة'
                      : 'لم ترسل أي مستندات بعد',
              message: q.isNotEmpty
                  ? (state.hasMore
                      ? 'البحث يشمل المستندات المحمّلة فقط؛ مرّر لتحميل المزيد.'
                      : null)
                  : inboxTab
                      ? 'ستظهر هنا المستندات التي تنتظر مراجعتك أو اعتمادك.'
                      : 'استخدم زر «مستند جديد» لإنشاء أول مستند.',
            ),
          ),
        ),
      ];
    } else {
      list = [
        SunaaSliverPad(
          sliver: DecoratedSliver(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppColors.rXl),
              border: Border.all(color: AppColors.border),
            ),
            sliver: SliverList.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: SunaaInk.rowDivider),
              itemBuilder: (context, i) {
                final d = docs[i];
                return DocumentRow(
                  document: d,
                  first: i == 0,
                  last: i == docs.length - 1,
                  onTap: () => context.push('/documents/${d.id}'),
                );
              },
            ),
          ),
        ),
        if (state.isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ];
    }

    return SunaaPushedPage(
      context: 'الطلبات',
      controller: _scroll,
      onRefresh: controller.refresh,
      bottomBar: SunaaActionBar(
        children: [
          SunaaButton(
            key: const Key('documents-new'),
            label: 'مستند جديد',
            icon: Icons.note_add_outlined,
            onPressed: () => context.push('/documents/new'),
          ),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(19, 6, 19, 0),
          sliver: SliverList.list(
            children: [
              SunaaPageIntro(
                title: 'المستندات',
                subtitle:
                    unit == null ? 'الوارد والصادر' : 'الوارد والصادر · $unit',
              ),
              SunaaSegmented<DocumentListType>(
                selected: _tab,
                onChanged: (t) => setState(() => _tab = t),
                segments: [
                  SunaaSegment(
                    key: const Key('documents-tab-inbox'),
                    value: DocumentListType.inbox,
                    label: 'الواردة',
                    count: _count(inbox),
                  ),
                  SunaaSegment(
                    key: const Key('documents-tab-sent'),
                    value: DocumentListType.sent,
                    label: 'الصادرة',
                    count: _count(sent),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SunaaSearchField(
                fieldKey: const Key('documents-search'),
                controller: _search,
                hint: 'العنوان أو رقم المستند أو المرسل',
                onChanged: (_) => setState(() {}),
              ),
              SunaaChipWrap(
                children: [
                  for (final f in DocumentStatusFilter.values)
                    SunaaChip(
                      key: Key('documents-filter-${f.name}'),
                      label: f.label,
                      selected: state.statusFilter == f,
                      onTap: () => controller.setStatusFilter(f),
                    ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        ...list,
      ],
    );
  }

  static bool _matches(Document d, String q) {
    final hay = [
      d.title,
      'doc-${d.id}',
      '${d.id}',
      d.documentNumber ?? '',
      d.creator.name,
      if (d.exportNumber != null) '${d.exportNumber}',
      if (d.importNumber != null) '${d.importNumber}',
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }
}

/// One document in the inbox or outbox: status pill and ID, the title, and
/// the sender and date.
class DocumentRow extends StatelessWidget {
  const DocumentRow({
    required this.document,
    required this.onTap,
    this.first = false,
    this.last = false,
    super.key,
  });

  final Document document;
  final VoidCallback onTap;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final d = document;
    final meta = [
      if (d.creator.name.isNotEmpty) d.creator.name,
      arabicShortDate(d.createdAt.toLocal()),
    ].join(' · ');
    final radius = BorderRadius.vertical(
      top: first ? const Radius.circular(AppColors.rXl) : Radius.zero,
      bottom: last ? const Radius.circular(AppColors.rXl) : Radius.zero,
    );
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('document-${d.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  documentStatusPill(d.status),
                  const Spacer(),
                  Text(
                    d.documentNumber ?? 'DOC-${d.id}',
                    textDirection: TextDirection.ltr,
                    style: sunaaLatin(size: 11),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                d.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The redesign's status pill for a document.
Widget documentStatusPill(DocumentStatus status) => switch (status) {
      DocumentStatus.approved => SunaaPill(
          label: 'معتمد',
          foreground: AppColors.sageText,
          background: AppColors.sage,
        ),
      DocumentStatus.pending => SunaaPill(
          label: 'قيد الانتظار',
          foreground: AppColors.accentText,
          background: AppColors.accentSoft,
        ),
      DocumentStatus.rejected => SunaaPill(
          label: 'مرفوض',
          foreground: AppColors.roseText,
          background: AppColors.roseBg,
        ),
    };
