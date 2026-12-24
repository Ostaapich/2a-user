import 'package:flutter/material.dart';

import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import 'otcommerce_product_media.dart';

class PostOrderBadge extends StatelessWidget {
  const PostOrderBadge(
    this.label, {
    super.key,
    required this.review,
    this.detail = false,
  });
  final String label;
  final bool review, detail;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Container(
      constraints: BoxConstraints(
        minHeight: 25,
        minWidth: detail ? (d.wide ? 105 : 112) : 0,
      ),
      decoration: BoxDecoration(
        color: review
            ? (d.bubble ? const Color(0xfffff1d4) : const Color(0xff483d2e))
            : d.inset,
        borderRadius: BorderRadius.circular(d.bubble ? 13 : 5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: d.text(12, FontWeight.w800, color: review ? d.warning : d.ink),
      ),
    );
  }
}

class PostOrderTicket extends StatelessWidget {
  const PostOrderTicket({
    super.key,
    required this.number,
    required this.description,
    required this.badge,
    required this.date,
    required this.amount,
    required this.onTap,
  });
  final String number, description, date, amount;
  final Widget badge;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: d.card(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(d.radius),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 136),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 9, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: Row(
                        spacing: 10,
                        children: [
                          Container(
                            width: 30,
                            height: 32,
                            decoration: BoxDecoration(
                              color: d.inset,
                              borderRadius: BorderRadius.circular(
                                d.controlRadius,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const PostIcon('shop', size: 18),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                Text(
                                  number,
                                  style: d.text(14, FontWeight.w800),
                                ),
                                if (description.isNotEmpty)
                                  Text(
                                    description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: d.text(
                                      12,
                                      FontWeight.w500,
                                      color: d.secondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Align(
                              widthFactor: 1,
                              alignment: Alignment.centerRight,
                              child: badge,
                            ),
                          ),
                          PostIcon('chevron', size: 14, color: d.secondary),
                        ],
                      ),
                    ),
                    Divider(height: 15, color: d.border),
                    const SizedBox(height: 8),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            date,
                            style: d.text(
                              13,
                              FontWeight.w500,
                              color: d.secondary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            amount,
                            textAlign: TextAlign.end,
                            style: d.text(16, FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PostOrderItem extends StatelessWidget {
  const PostOrderItem({
    super.key,
    required this.title,
    required this.details,
    required this.amount,
    this.image,
    this.provider,
    this.onOpen,
    this.titleKey,
    this.imageKey,
  });
  final String title, details, amount;
  final String? image, provider;
  final VoidCallback? onOpen;
  final Key? titleKey, imageKey;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    Widget interactive(Key? key, Widget child) =>
        onOpen == null ? child : InkWell(key: key, onTap: onOpen, child: child);
    final picture = interactive(
      imageKey,
      ClipRRect(
        borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
        child: SizedBox(
          width: 76,
          height: d.wide ? 76 : 80,
          child: OtcommerceProductImage(url: image, fit: BoxFit.cover),
        ),
      ),
    );
    if (!d.wide) {
      final secondary = d.text(
        12,
        FontWeight.w700,
        height: 14 / 12,
        color: d.secondary,
      );
      return DecoratedBox(
        decoration: d.card(),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              picture,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (provider != null) ...[
                      Text(
                        provider!,
                        style: d.text(
                          11,
                          FontWeight.w700,
                          color: d.secondary,
                          height: 13 / 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: d.text(14, FontWeight.w700, height: 17 / 14),
                    ),
                    const SizedBox(height: 6),
                    Text(details, style: secondary),
                    const SizedBox(height: 6),
                    Text(
                      amount,
                      style: d.text(14, FontWeight.w800, height: 17 / 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        picture,
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: interactive(
                        titleKey,
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: d.text(17, FontWeight.w800, height: 20 / 17),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        amount,
                        textAlign: TextAlign.right,
                        style: d.text(16, FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                Text(
                  [if (provider != null) provider, details].join(' · '),
                  style: d.text(
                    13,
                    FontWeight.w500,
                    color: d.secondary,
                    height: 20 / 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class PostOrderEstimate extends StatelessWidget {
  const PostOrderEstimate(this.amount, {super.key, this.checkout = false});
  final bool checkout;
  final String amount;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            tr(context, ru: 'Предварительно', zh: '预估总价'),
            style: d.text(
              checkout && d.wide ? 15 : 14,
              d.wide ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: Text(
            amount,
            textAlign: TextAlign.end,
            style: checkout
                ? d.text(20, FontWeight.w800)
                : d.text(17, FontWeight.w800, height: 20 / 17),
          ),
        ),
      ],
    );
  }
}
