import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/pixso_top_menu_surface.dart';
import '../application/client_codes_controller.dart';
import 'client_switcher_sheet.dart';

class ClientSwitcherButton extends ConsumerWidget {
  const ClientSwitcherButton({
    super.key,
    this.cargo = false,
    this.cargoHorizontalPadding,
    this.cargoHeight,
  });
  final bool cargo;
  final double? cargoHorizontalPadding;
  final double? cargoHeight;

  static const _contentColor = Color(0xFF2F2F2F);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(clientCodesControllerProvider);

    final placeholder = tr(context, ru: 'Код клиента', zh: '客户代码');
    final label = state.when(
      data: (s) => (s.activeCode ?? placeholder),
      loading: () => '…',
      error: (_, _) => placeholder,
    );
    final scale = AppLayout.compactScale(context);

    final bubble = AppInterfaceStyle.isBubble(context);
    if (cargo || bubble) {
      final design = CargoDesign(context);
      final padding = cargoHorizontalPadding ?? (bubble ? 14.0 : null);
      final extraPadding = padding == null ? 0.0 : (padding - 10) * 2;
      final outline = design.outline(radius: 12, height: cargoHeight ?? 40);
      return OutlinedButton(
        style: outline.copyWith(
          // Desktop visual density can shrink a minimum height on Flutter web.
          fixedSize: cargoHeight == null
              ? null
              : WidgetStatePropertyAll(Size.fromHeight(cargoHeight!)),
          tapTargetSize: bubble || cargoHeight != null
              ? MaterialTapTargetSize.padded
              : null,
          padding: padding == null
              ? null
              : WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: padding, vertical: 6),
                ),
        ),
        onPressed: () => _open(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 90 - extraPadding,
            maxWidth: 166 - extraPadding,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: padding == null || bubble
                      ? design.text(14, FontWeight.w800, lineHeight: 17)
                      : design
                            .text(15, FontWeight.w800, lineHeight: 18)
                            .copyWith(letterSpacing: 0),
                ),
              ),
              const SizedBox(width: 10),
              CargoIcon('chevronDown', width: 8, color: design.secondary),
            ],
          ),
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(18 * scale),
        child: PixsoTopMenuSurface(
          minWidth: 108,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8 * scale,
                height: 8 * scale,
                decoration: BoxDecoration(
                  color: context.brandPrimary,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: [
                    BoxShadow(
                      color: context.brandPrimary.withValues(alpha: 0.32),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8 * scale),
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: 48 * scale,
                  maxWidth: 92 * scale,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: TextStyle(
                    color: context.appForeground(_contentColor),
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    height: 18 / 15,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              SizedBox(width: 8 * scale),
              SizedBox(
                width: 12 * scale,
                height: 18 * scale,
                child: Icon(
                  CupertinoIcons.chevron_down,
                  color: context.appForeground(_contentColor),
                  size: 13 * scale,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context) => showClientSwitcherSheet(context);
}
