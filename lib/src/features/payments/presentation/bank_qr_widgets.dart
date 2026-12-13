part of 'bank_qr_payment_screen.dart';

extension _BankQrCode on _BankQrPaymentSheetState {
  Widget _qrImage() => SizedBox(
    width: 220,
    child: widget.selection?.qrImageUrl != null
        ? Image(
            image: authenticatedImageProvider(
              context,
              ApiConfig.getMediaUrl(widget.selection!.qrImageUrl!),
            ),
            width: 220,
            height: 220,
            fit: BoxFit.contain,
            frameBuilder: (context, child, frame, synchronous) {
              if (synchronous || frame != null) {
                return child;
              }
              return SizedBox(
                width: 220,
                height: 220,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: ExcludeSemantics(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: AppSkeleton(kind: SkeletonKind.bar),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(context, ru: 'Загрузка QR-кода…', zh: '正在加载二维码…'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              );
            },
            errorBuilder: (_, error, stack) => SizedBox(
              width: 220,
              height: 220,
              child: Center(
                child: Text(
                  tr(context, ru: 'Не удалось загрузить QR', zh: '无法加载二维码'),
                ),
              ),
            ),
          )
        : QrImageView(
            data: _result!.qrPayload,
            version: QrVersions.auto,
            size: 220,
            backgroundColor: Colors.white,
            errorStateBuilder: (context, error) => SizedBox(
              width: 220,
              height: 220,
              child: Center(
                child: Text(tr(context, ru: 'Ошибка QR', zh: 'QR 错误')),
              ),
            ),
          ),
  );
}

class _BankQrLoadingCard extends StatelessWidget {
  const _BankQrLoadingCard();

  @override
  Widget build(BuildContext context) {
    return AppSkeleton(
      kind: SkeletonKind.payment,
      label: tr(context, ru: 'Готовим QR', zh: '正在生成二维码'),
    );
  }
}

class _BankQrSectionCard extends StatelessWidget {
  const _BankQrSectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: double.infinity,
      decoration: design.box(color: design.inset, radius: 13),
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(icon, color: design.secondary, size: 19),
              Expanded(
                child: Text(title, style: design.text(16, FontWeight.w800)),
              ),
            ],
          ),
          child,
        ],
      ),
    );
  }
}

class _BankQrPrimaryButton extends StatelessWidget {
  const _BankQrPrimaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isLoading = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: design.filled().copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? design.inset
                : design.accent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? design.secondary
                : design.onAccent,
          ),
          textStyle: WidgetStatePropertyAll(
            design.text(14, FontWeight.w800, lineHeight: 18),
          ),
        ),
        onPressed: isLoading ? null : onTap,
        child: isLoading
            ? SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: design.secondary,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  Icon(icon, size: 18),
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
  }
}

class _BankQrSecondaryButton extends StatelessWidget {
  const _BankQrSecondaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: design.outline(radius: 12, height: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            Icon(icon, size: 18),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}
