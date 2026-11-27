import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'warehouse_address_feedback.dart';

Future<void> showWarehouseAddressCopyBanner(BuildContext context) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: false,
    barrierDismissible: false,
    barrierColor: const Color(0x66171611),
    builder: (_) => Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: const SizedBox.expand(),
          ),
        ),
        const SafeArea(child: WarehouseAddressCopyBannerContent()),
      ],
    ),
  );
}

class WarehouseAddressCopyBannerContent extends StatelessWidget {
  const WarehouseAddressCopyBannerContent({super.key});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    const tone = WarehouseAddressTone.success;
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: design.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 392),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: design.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: tone.fill(design),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: CargoIcon(
                            tone.icon,
                            width: 22,
                            color: tone.ink(design),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(
                            context,
                            ru: 'Адрес склада скопирован',
                            zh: '仓库地址已复制',
                          ),
                          style: design
                              .text(23, FontWeight.w800)
                              .copyWith(height: 26 / 23),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr(
                  context,
                  ru: 'Вставьте адрес с кодом в заказ на маркетплейсе.',
                  zh: '请将带客户代码的地址粘贴到电商订单中。',
                ),
                style: design
                    .text(15, FontWeight.w600)
                    .copyWith(height: 21 / 15),
              ),
              const SizedBox(height: 7),
              Text(
                tr(
                  context,
                  ru: 'Сделайте скриншот с адресом, кодом и телефоном. Затем на Главной нажмите «Проверить адрес».',
                  zh: '截取含地址、客户代码和电话的页面，然后在首页点击“核对地址”。',
                ),
                style: design
                    .text(
                      14,
                      FontWeight.w600,
                      color: warehouseAddressSecondary(design),
                    )
                    .copyWith(height: 20 / 14),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: design
                    .filled(height: 52)
                    .copyWith(
                      elevation: const WidgetStatePropertyAll(0),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      textStyle: WidgetStatePropertyAll(
                        design
                            .text(15, FontWeight.w800)
                            .copyWith(height: 20 / 15),
                      ),
                    ),
                child: Text(tr(context, ru: 'Понятно', zh: '明白了')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
