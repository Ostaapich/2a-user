import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:twoalogistic_shared/twoalogistic_shared.dart';

import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../payments/presentation/cargo_payment_sheet.dart';
import '../../post/presentation/post_design.dart';
import '../../training/presentation/training_target.dart';
import '../../../core/utils/locale_text.dart';

const _actionSize = 44.0;

class CargoChatSwipeRow extends StatefulWidget {
  const CargoChatSwipeRow({
    super.key,
    required this.actionsOpen,
    required this.onActionsChanged,
    required this.onReply,
    required this.actions,
    required this.child,
  });

  final bool actionsOpen;
  final ValueChanged<bool> onActionsChanged;
  final VoidCallback onReply;
  final List<Widget> actions;
  final Widget child;

  @override
  State<CargoChatSwipeRow> createState() => _CargoChatSwipeRowState();
}

class _CargoChatSwipeRowState extends State<CargoChatSwipeRow> {
  static const _actionGap = 4.0;
  static const _revealGap = 6.0;
  static const _swipeThreshold = 42.0;
  double? _dragDistance;

  double get _actionsWidth => widget.actions.isEmpty
      ? 0
      : widget.actions.length * _actionSize +
            (widget.actions.length - 1) * _actionGap +
            _revealGap;

  void _endDrag() {
    final distance = _dragDistance ?? 0;
    setState(() => _dragDistance = null);
    if (distance <= -_swipeThreshold) {
      if (widget.actionsOpen) {
        widget.onActionsChanged(false);
      } else {
        widget.onReply();
      }
    } else if (distance >= _swipeThreshold && _actionsWidth > 0) {
      widget.onActionsChanged(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final width = _actionsWidth;
    final opened = widget.actionsOpen && width > 0;
    final extent = ((opened ? width : 0.0) + (_dragDistance ?? 0.0)).clamp(
      opened ? 0.0 : -_actionSize,
      width,
    );
    final toggle = width > 0 ? () => widget.onActionsChanged(!opened) : null;

    return TapRegion(
      onTapOutside: opened ? (_) => widget.onActionsChanged(false) : null,
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(
            label: tr(context, ru: 'Ответить с цитатой', zh: '引用回复'),
          ): widget.onReply,
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: toggle,
          onSecondaryTap: toggle,
          onHorizontalDragStart: (_) => setState(() => _dragDistance = 0),
          onHorizontalDragUpdate: (details) => setState(() {
            _dragDistance = (_dragDistance ?? 0) + details.delta.dx;
          }),
          onHorizontalDragCancel: () => setState(() => _dragDistance = null),
          onHorizontalDragEnd: (_) => _endDrag(),
          child: ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: extent),
              duration: _dragDistance == null
                  ? const Duration(milliseconds: 180)
                  : Duration.zero,
              curve: Curves.easeOutCubic,
              child: widget.child,
              builder: (context, position, child) => Stack(
                alignment: Alignment.centerRight,
                children: [
                  if (position < 0)
                    Positioned(
                      right: 0,
                      child: ExcludeSemantics(
                        child: SizedBox(
                          width: -position,
                          child: CargoIcon(
                            'paymentChatReply',
                            width: 20,
                            height: 20,
                            color: design.secondary,
                          ),
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(position < 0 ? position : 0, 0),
                    child: Row(
                      children: [
                        if (position > 0 && width > 0)
                          SizedBox(
                            width: position,
                            height: _actionSize,
                            child: ClipRect(
                              child: OverflowBox(
                                alignment: Alignment.centerLeft,
                                minWidth: width,
                                maxWidth: width,
                                child: ExcludeSemantics(
                                  excluding: !opened,
                                  child: IgnorePointer(
                                    ignoring: !opened,
                                    child: Row(
                                      spacing: _actionGap,
                                      children: widget.actions,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Expanded(child: child!),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CargoChatActionIcon extends StatelessWidget {
  const CargoChatActionIcon({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.danger = false,
  });

  final String label;
  final String icon;
  final VoidCallback onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = danger
        ? (design.dark ? const Color(0xFFFFADA8) : const Color(0xFFA03436))
        : design.ink;
    return SizedBox.square(
      dimension: _actionSize,
      child: IconButton.outlined(
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: design.surface,
          foregroundColor: ink,
          side: BorderSide(color: design.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: CargoIcon(icon, width: 19, height: 19, color: ink),
      ),
    );
  }
}

class CargoChatQuote extends StatelessWidget {
  const CargoChatQuote({
    super.key,
    required this.message,
    this.title,
    this.onDismiss,
    this.inset = false,
  });

  final ChatMessage? message;
  final String? title;
  final VoidCallback? onDismiss;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final message = this.message;
    final label =
        title ??
        (message == null
            ? tr(context, ru: 'Цитата', zh: '引用')
            : message.isFromClient
            ? tr(context, ru: 'Вы', zh: '你')
            : message.senderName);
    final preview = message == null
        ? tr(context, ru: 'Сообщение недоступно', zh: '消息不可用')
        : message.content.isNotEmpty
        ? message.content
        : message.attachments.firstOrNull?.fileName ?? '';
    return Container(
      decoration: design.box(
        color: inset ? design.inset : design.surface,
        radius: 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
              margin: const EdgeInsets.only(left: 4, top: 4, bottom: 4),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: design.accent, width: 3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: design.text(13, FontWeight.w800, lineHeight: 17),
                  ),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: design.text(
                      12,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: tr(context, ru: 'Отменить', zh: '取消'),
              onPressed: onDismiss,
              icon: CargoIcon(
                'catalogClose',
                width: 18,
                color: design.secondary,
              ),
            ),
        ],
      ),
    );
  }
}

class CargoChatActionRow extends StatelessWidget {
  const CargoChatActionRow({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.description,
    this.danger = false,
    this.iconFill,
    this.trailingIcon,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final String? description;
  final bool danger;
  final Color? iconFill;
  final Widget? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = danger
        ? (design.dark ? const Color(0xFFFFADA8) : const Color(0xFFA03436))
        : design.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: description == null ? 48 : 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            child: Row(
              spacing: description == null ? 9 : 11,
              children: [
                if (description != null)
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: iconFill ?? design.muted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: icon,
                  )
                else
                  icon,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text(
                        label,
                        style: design.text(
                          description == null ? 15 : 16,
                          danger || description != null
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      if (description case final text?)
                        Text(
                          text,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (description != null)
                  trailingIcon ??
                      CargoIcon('chevron', width: 12, color: design.secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CargoChatPageHeader extends StatelessWidget {
  const CargoChatPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.backButtonKey,
    this.spacing = 10,
  });

  final Key? backButtonKey;
  final double spacing;

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      spacing: spacing,
      children: [
        SizedBox.square(
          dimension: 44,
          child: OutlinedButton(
            key: backButtonKey,
            onPressed:
                onBack ??
                () {
                  if (GoRouter.maybeOf(context) case final router?) {
                    if (router.canPop()) {
                      router.pop();
                    } else {
                      router.go('/');
                    }
                  } else {
                    Navigator.maybePop(context);
                  }
                },
            style: design
                .outline(radius: 12)
                .copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
            child: Tooltip(
              message: tr(context, ru: 'Назад', zh: '返回'),
              child: CargoIcon('noCodeBack', width: 21, color: design.ink),
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            style: design.text(27, FontWeight.w800, lineHeight: 32),
          ),
        ),
      ],
    );
  }
}

class CargoChatDateDivider extends StatelessWidget {
  const CargoChatDateDivider({
    super.key,
    required this.date,
    this.padding = const EdgeInsets.only(top: 6, bottom: 14),
  });

  final DateTime date;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Padding(
      padding: padding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: Center(
          child: Text(
            DateFormat.yMMMMd(
              AppCopy.languageOf(context),
            ).format(date).replaceFirst(RegExp(r'\sг\.$'), ''),
            style: design.text(
              12,
              FontWeight.w700,
              color: design.secondary,
              lineHeight: 17,
            ),
          ),
        ),
      ),
    );
  }
}

class CargoChatEmptyState extends StatelessWidget {
  const CargoChatEmptyState({
    super.key,
    required this.icon,
    required this.description,
  });

  final String icon;
  final String description;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        padding: const EdgeInsets.all(12),
        decoration: design.box(color: design.inset, radius: 13),
        child: Row(
          spacing: 10,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: design.muted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: CargoIcon(icon, width: 18, color: design.ink),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(
                    tr(context, ru: 'Сообщений пока нет', zh: '暂无消息'),
                    style: design.text(15, FontWeight.w800, lineHeight: 20),
                  ),
                  Text(
                    description,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 17,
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
}

Future<bool?> confirmCargoChatMessageDeletion(
  BuildContext context,
  ChatMessage message,
) {
  final design = CargoDesign(context);
  return showBlurredModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x5714110F),
    backdropBlurSigma: 6,
    mobileBorderRadius: cargoPaymentRadius,
    builder: (sheetContext) => CargoPaymentSheet(
      title: tr(context, ru: 'Удалить сообщение?', zh: '删除消息？'),
      footer: Row(
        spacing: 8,
        children: [
          Expanded(
            child: OutlinedButton(
              style: design.outline(radius: 12, height: 48),
              onPressed: () => Navigator.pop(sheetContext, false),
              child: Text(tr(context, ru: 'Отмена', zh: '取消')),
            ),
          ),
          Expanded(
            child: OutlinedButton(
              style: design
                  .outline(radius: 12, height: 48)
                  .copyWith(
                    backgroundColor: WidgetStatePropertyAll(
                      design.dark
                          ? const Color(0xFF482C2B)
                          : const Color(0xFFFBE6E3),
                    ),
                    foregroundColor: WidgetStatePropertyAll(
                      design.dark
                          ? const Color(0xFFFFADA8)
                          : const Color(0xFFA03436),
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(
                        color: design.dark
                            ? const Color(0xFFFFADA8)
                            : const Color(0xFFA03436),
                      ),
                    ),
                  ),
              onPressed: () => Navigator.pop(sheetContext, true),
              child: Text(tr(context, ru: 'Удалить', zh: '删除')),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            tr(
              context,
              ru: 'Сообщение исчезнет из переписки у вас и у менеджера.',
              zh: '这条消息将从对话中移除。',
            ),
            style: design.text(14, FontWeight.w600, color: design.secondary),
          ),
          CargoChatQuote(
            message: message,
            title:
                '${tr(context, ru: 'Вы', zh: '你')} · ${DateFormat('HH:mm').format(message.createdAt.toLocal())}',
            inset: true,
          ),
        ],
      ),
    ),
  );
}

void showCargoChatAttachmentPicker(
  BuildContext context, {
  required bool forReceipts,
  required VoidCallback onCamera,
  required VoidCallback onGallery,
  required VoidCallback onDocument,
}) {
  HapticFeedback.mediumImpact();
  showBlurredModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: forReceipts ? cargoPaymentScrim : const Color(0x5914110F),
    backdropBlurSigma: 6,
    mobileBorderRadius: cargoPaymentRadius,
    builder: (sheetContext) => _CargoChatAttachmentPickerSheet(
      forReceipts: forReceipts,
      onCamera: () {
        Navigator.pop(sheetContext);
        onCamera();
      },
      onGallery: () {
        Navigator.pop(sheetContext);
        onGallery();
      },
      onDocument: () {
        Navigator.pop(sheetContext);
        onDocument();
      },
    ),
  );
}

class _CargoChatAttachmentPickerSheet extends StatelessWidget {
  const _CargoChatAttachmentPickerSheet({
    required this.forReceipts,
    required this.onCamera,
    required this.onGallery,
    required this.onDocument,
  });

  final bool forReceipts;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onDocument;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final iconFill = forReceipts ? null : design.surface;
    final trailing = forReceipts
        ? null
        : CargoIcon('supportChatNext', width: 17, color: design.secondary);
    Widget divider() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Divider(color: design.border, height: 1, thickness: 1),
    );
    return CargoPaymentSheet(
      title: forReceipts
          ? tr(context, ru: 'Прикрепить чек', zh: '附加凭证')
          : tr(context, ru: 'Прикрепить файл', zh: '附加文件'),
      child: Container(
        decoration: design.box(color: design.inset, radius: 14),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: Column(
          spacing: forReceipts ? 1 : 0,
          children: [
            CargoChatActionRow(
              iconFill: iconFill,
              trailingIcon: trailing,
              icon: CargoIcon(
                forReceipts ? 'paymentChatCamera' : 'supportChatCamera',
                width: 19,
                color: design.ink,
              ),
              label: tr(context, ru: 'Камера', zh: '相机'),
              description: forReceipts
                  ? tr(context, ru: 'Сфотографировать чек', zh: '拍摄凭证')
                  : tr(context, ru: 'Сделать фото', zh: '拍照'),
              onTap: onCamera,
            ),
            if (!forReceipts) divider(),
            CargoChatActionRow(
              iconFill: iconFill,
              trailingIcon: trailing,
              icon: CargoIcon(
                forReceipts ? 'photo' : 'supportChatPhoto',
                width: 19,
                color: design.ink,
              ),
              label: tr(context, ru: 'Галерея', zh: '相册'),
              description: forReceipts
                  ? tr(context, ru: 'Выбрать фото или скриншот', zh: '选择截图或照片')
                  : tr(context, ru: 'Выбрать фото', zh: '选择照片'),
              onTap: onGallery,
            ),
            if (!forReceipts) divider(),
            CargoChatActionRow(
              iconFill: iconFill,
              trailingIcon: trailing,
              icon: CargoIcon(
                forReceipts ? 'invoiceReceipt' : 'supportChatDocument',
                width: 19,
                color: design.ink,
              ),
              label: tr(context, ru: 'Документ', zh: '文档'),
              description: tr(context, ru: 'Выбрать файл', zh: '选择文件'),
              onTap: onDocument,
            ),
          ],
        ),
      ),
    );
  }
}

typedef CargoChatPendingFile = ({String name, VoidCallback? remove});

class CargoChatComposer extends StatelessWidget {
  const CargoChatComposer({
    super.key,
    required this.controller,
    required this.trainingTargetId,
    required this.editing,
    required this.replyTo,
    required this.attachments,
    required this.isUploading,
    required this.busy,
    required this.savingEdit,
    required this.onFocusAvailable,
    required this.onCancelEdit,
    required this.onCancelReply,
    required this.onAttach,
    required this.onSend,
    this.onQuickSend,
    this.post = false,
  });

  final bool post;
  final TextEditingController controller;
  final String trainingTargetId;
  final ChatMessage? editing;
  final ChatMessage? replyTo;
  final List<CargoChatPendingFile> attachments;
  final bool isUploading;
  final bool busy;
  final bool savingEdit;
  final ValueChanged<FocusNode> onFocusAvailable;
  final VoidCallback onCancelEdit;
  final VoidCallback onCancelReply;
  final VoidCallback onAttach;
  final VoidCallback? onQuickSend;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final postal = post ? PostDesign(context) : null;
    final inputStyle = design.text(
      14,
      post ? FontWeight.w500 : FontWeight.w600,
      lineHeight: post ? 17 : 20,
    );
    final editing = this.editing;
    final replyTo = this.replyTo;
    final attachmentEnabled = editing == null && !isUploading && !busy;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: postal?.wide == true
            ? const EdgeInsets.fromLTRB(2, 14, 2, 13)
            : post
            ? const EdgeInsets.all(4)
            : const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        decoration: postal != null && postal.wide
            ? BoxDecoration(
                border: Border(top: BorderSide(color: postal.border)),
              )
            : postal?.card() ??
                  design.box(radius: 16, bubbleRadius: 17.16, raised: true),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (editing != null)
              CargoChatQuote(
                message: editing,
                title: tr(context, ru: 'Редактирование сообщения', zh: '编辑消息'),
                inset: true,
                onDismiss: busy ? null : onCancelEdit,
              )
            else if (replyTo != null)
              CargoChatQuote(
                message: replyTo,
                title: tr(
                  context,
                  ru: 'Ответ с цитатой · ${replyTo.senderName}',
                  en: 'Response with quote · ${replyTo.senderName}',
                  be: 'Адказ з цытатай · ${replyTo.senderName}',
                  zh: '引用回复 · ${replyTo.senderName}',
                ),
                inset: true,
                onDismiss: busy ? null : onCancelReply,
              ),
            if (editing == null && (attachments.isNotEmpty || isUploading))
              _buildPendingAttachments(context, attachments, isUploading),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: postal?.wide == true
                  ? 10
                  : post
                  ? 5
                  : 7,
              children: [
                if (editing == null)
                  _CargoChatComposerButton(
                    iconName: 'paymentChatAttach',
                    postIcon: post ? 'attach' : null,
                    onTap: attachmentEnabled ? onAttach : null,
                    onLongPress: attachmentEnabled ? onQuickSend : null,
                    tooltip: tr(context, ru: 'Прикрепить', zh: '附加'),
                  ),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: AppOutlinedInputFrame(
                      radius: post ? 8 : 10,
                      bubbleRadius: post ? 18 : 17.6,
                      fillColor: design.inset,
                      borderColor: postal?.border ?? design.inputBorder,
                      focusedBorderColor: postal?.accent ?? design.accent,
                      compact: false,
                      builder: (context, focusNode) {
                        onFocusAvailable(focusNode);
                        return TrainingTarget(
                          id: trainingTargetId,
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            minLines: 1,
                            maxLines: 4,
                            readOnly: savingEdit,
                            inputFormatters: editing == null
                                ? null
                                : [LengthLimitingTextInputFormatter(5000)],
                            textInputAction: TextInputAction.newline,
                            decoration: InputDecoration(
                              filled: false,
                              hintText: tr(context, ru: 'Сообщение', zh: '消息'),
                              hintStyle: inputStyle.copyWith(
                                color: design.secondary,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: post
                                  ? const EdgeInsets.fromLTRB(12, 14, 12, 13)
                                  : const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 12,
                                    ),
                              isDense: true,
                            ),
                            style: inputStyle,
                            textCapitalization: TextCapitalization.sentences,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final canSend =
                        !busy &&
                        !isUploading &&
                        (value.text.trim().isNotEmpty ||
                            (editing == null && attachments.isNotEmpty));
                    return _CargoChatComposerButton(
                      iconName: editing == null
                          ? 'paymentChatSend'
                          : 'trackReviewCheck',
                      postIcon: !post
                          ? null
                          : editing == null
                          ? 'send'
                          : 'check',
                      active: true,
                      isLoading: busy,
                      onTap: canSend ? () => onSend(value.text) : null,
                      tooltip: editing == null
                          ? tr(context, ru: 'Отправить', zh: '发送')
                          : tr(context, ru: 'Сохранить изменения', zh: '保存修改'),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingAttachments(
    BuildContext context,
    List<CargoChatPendingFile> attachments,
    bool isUploading,
  ) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 132),
      child: SingleChildScrollView(
        child: Column(
          spacing: 6,
          children: [
            if (isUploading) const AppParcelLoadingIndicator(),
            for (final attachment in attachments)
              Container(
                decoration: design.box(radius: 9),
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.only(left: 8),
                child: Row(
                  spacing: 8,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: design.inset,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: CargoIcon(
                        'invoiceReceipt',
                        width: 17,
                        color: design.ink,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        attachment.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: design.text(13, FontWeight.w700, lineHeight: 18),
                      ),
                    ),
                    IconButton(
                      tooltip: tr(context, ru: 'Убрать вложение', zh: '移除附件'),
                      onPressed: busy ? null : attachment.remove,
                      icon: CargoIcon(
                        'catalogClose',
                        width: 18,
                        color: design.secondary,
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
}

class _CargoChatComposerButton extends StatelessWidget {
  const _CargoChatComposerButton({
    required this.iconName,
    this.postIcon,
    required this.onTap,
    required this.tooltip,
    this.onLongPress,
    this.isLoading = false,
    this.active = false,
  });

  final String iconName;
  final String? postIcon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String tooltip;
  final bool isLoading;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final postal = postIcon == null ? null : PostDesign(context);
    final corners = postal == null
        ? design.corners(12, 22)
        : design.corners(8, 18);
    final enabled = onTap != null;
    final filled = active && enabled;
    final fill = filled
        ? design.accent
        : postal != null || active || !enabled
        ? design.inset
        : design.surface;
    final ink = filled
        ? design.onAccent
        : enabled
        ? postal?.accent ?? design.ink
        : design.secondary;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: corners,
            side: filled || postal != null
                ? BorderSide.none
                : BorderSide(color: design.border),
          ),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: corners,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: isLoading
                    ? SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ink,
                        ),
                      )
                    : postIcon != null
                    ? PostIcon(postIcon!, color: ink)
                    : CargoIcon(iconName, width: 21, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
