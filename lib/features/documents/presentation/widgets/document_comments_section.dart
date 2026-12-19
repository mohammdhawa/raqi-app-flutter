import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart';
import '../../domain/document.dart';
import '../providers/document_comments_controller.dart';

class DocumentCommentsSection extends ConsumerStatefulWidget {
  const DocumentCommentsSection({
    super.key,
    required this.documentId,
    this.onScrollToBottom,
  });

  final int documentId;
  final VoidCallback? onScrollToBottom;

  @override
  ConsumerState<DocumentCommentsSection> createState() =>
      _DocumentCommentsSectionState();
}

class _DocumentCommentsSectionState
    extends ConsumerState<DocumentCommentsSection> {
  final _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () =>
          ref.read(documentCommentsProvider(widget.documentId).notifier).load(),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _onSend() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final controller =
        ref.read(documentCommentsProvider(widget.documentId).notifier);
    final created = await controller.addComment(
      comment: text,
      visibility: 'all',
    );

    if (!mounted) return;

    if (created != null) {
      _textController.clear();
      widget.onScrollToBottom?.call();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusRejected,
          content: const Text('حدث خطأ، حاول مرة أخرى'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentCommentsProvider(widget.documentId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSubhead(
          'التعليقات',
          meta: state.comments.isEmpty ? null : '${state.comments.length}',
          top: 12,
        ),
        _CommentListArea(state: state),
        const SizedBox(height: 14),
        Text(
          'أضف تعليقاً',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 7),
        _ComposeBar(
          controller: _textController,
          isPosting: state.isPosting,
          onSend: state.isPosting ? null : _onSend,
        ),
      ],
    );
  }
}

class _CommentListArea extends StatelessWidget {
  const _CommentListArea({required this.state});
  final DocumentCommentsState state;

  @override
  Widget build(BuildContext context) {
    if (state.isLoading) {
      return const SunaaPaddedCard(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.comments.isEmpty) {
      return SunaaPaddedCard(
        child: Text(
          'لا توجد تعليقات بعد',
          style: TextStyle(fontSize: 12, color: AppColors.text2),
        ),
      );
    }

    return SunaaCardList(
      children: [
        for (final c in state.comments) _CommentTile(comment: c),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});
  final DocumentComment comment;

  @override
  Widget build(BuildContext context) {
    final name = comment.user.name;
    return Padding(
      key: ValueKey('comment-${comment.id}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SunaaTintAvatar(
                name: name,
                tint: SunaaTintAvatar.tintFor(name),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      relativeWhen(comment.createdAt, DateTime.now()),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.text2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          SelectableText(
            comment.comment,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.text,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposeBar extends StatelessWidget {
  const _ComposeBar({
    required this.controller,
    required this.isPosting,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isPosting;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const ValueKey('comment-input'),
      controller: controller,
      enabled: !isPosting,
      maxLines: 4,
      minLines: 1,
      maxLength: 2000,
      textInputAction: TextInputAction.newline,
      style: TextStyle(fontSize: 13, color: AppColors.text),
      decoration: InputDecoration(
        hintText: 'اكتب تعليقك على المستند...',
        counterText: '',
        filled: true,
        fillColor: AppColors.surface,
        suffixIcon: isPosting
            ? const Padding(
                padding: EdgeInsets.all(13),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : IconButton(
                key: const ValueKey('comment-send'),
                tooltip: 'إرسال التعليق',
                onPressed: onSend,
                icon: Icon(Icons.send_rounded,
                    size: 20, color: AppColors.primary),
              ),
      ),
    );
  }
}
