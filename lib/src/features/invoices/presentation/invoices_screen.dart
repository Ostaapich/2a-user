import '../../auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../training/presentation/training_target.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/runtime/app_runtime_info.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/models/status_timeline_entry.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/network/api_config.dart';
import '../../../core/utils/locale_text.dart';
import '../../carriers/presentation/client_carrier_tracking_panel.dart';
import '../../payments/data/payment_operator_status.dart';
import '../../post/presentation/post_payment.dart';
import '../../payments/presentation/bank_qr_payment_screen.dart';
import '../../payments/data/invoice_payment_options.dart';
import '../../payments/data/invoice_payment_method_drafts.dart';
import '../../payments/presentation/invoice_payment_method_sheet.dart';
import '../../payments/presentation/invoice_gift_sheet.dart';
import '../../payments/presentation/invoice_gift_visuals.dart';
import '../../payments/presentation/cargo_payment_sheet.dart';
import '../../payments/presentation/client_payment_summary_panel.dart';
import '../../payments/presentation/payment_operator_sleeping_notice.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../clients/application/initial_client_route.dart';
import '../../assemblies/domain/box.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../../referral/data/referral_provider.dart';
import '../../referral/presentation/referral_panels.dart';
import '../../shell/application/shell_branch_provider.dart';
import '../data/invoices_provider.dart';
import '../domain/early_payment_benefit.dart';
import '../domain/invoice_item.dart';
import 'cargo_invoice_design.dart';
import 'invoice_bonus_panel.dart';

// A list row displays invoice data only. Start the bonus lookup on opening
// an eligible invoice, in parallel with the full invoice if needed.
ReferralData? _invoiceBonusPreview(WidgetRef ref, InvoiceItem item) {
  if (item.isPost || item.status.toLowerCase() != 'unpaid') return null;
  return ref.read(referralProvider).whenOrNull(data: (value) => value);
}

bool _isInvoiceUnpaid(InvoiceItem item) {
  final status = item.status.toLowerCase();
  return status == 'unpaid' || status == 'pending';
}

@visibleForTesting
bool canStartInvoicePayment(InvoiceItem item) =>
    item.earlyPaymentBenefit?.requiresSelectionBeforePayment != true;

String _earlyPaymentBenefitTitle(
  BuildContext context,
  EarlyPaymentBenefitType type,
) {
  return switch (type) {
    EarlyPaymentBenefitType.priceLock => tr(
      context,
      ru: 'Защита от изменения таможенных пошлин',
      zh: '海关税费变动保障',
    ),
    EarlyPaymentBenefitType.freeInsurance => tr(
      context,
      ru: 'Бесплатная страховка',
      zh: '免费货物保险',
    ),
    EarlyPaymentBenefitType.bonusKg => tr(
      context,
      ru: 'Бонусные килограммы',
      zh: '奖励公斤数',
    ),
  };
}

IconData _earlyPaymentBenefitIcon(EarlyPaymentBenefitType type) {
  return switch (type) {
    EarlyPaymentBenefitType.priceLock => Icons.lock_outline_rounded,
    EarlyPaymentBenefitType.freeInsurance => Icons.verified_user_outlined,
    EarlyPaymentBenefitType.bonusKg => Icons.scale_outlined,
  };
}

String _earlyPaymentBenefitValue(
  BuildContext context,
  EarlyPaymentBenefitOption option,
) {
  final value = option.projectedValue;
  return switch (option.type) {
    EarlyPaymentBenefitType.priceLock =>
      value.unitRate == null
          ? tr(context, ru: 'Текущая цена доставки', zh: '当前运输价格')
          : '\$${value.unitRate!.toStringAsFixed(2)}/${value.unit == 'm3' ? cargoInvoiceCubicMeter(context) : cargoInvoiceKg(context)}',
    EarlyPaymentBenefitType.freeInsurance =>
      value.waivedInsuranceUsd == null || value.waivedInsuranceUsd! <= 0
          ? tr(context, ru: 'Страховка за наш счёт', zh: '保险费用由我们承担')
          : tr(
              context,
              ru: 'Страховка за наш счёт — до \$${value.waivedInsuranceUsd!.toStringAsFixed(2)}',
              en: 'Insurance at our expense up to \$${value.waivedInsuranceUsd!.toStringAsFixed(2)}',
              be: 'Страхаванне за наш кошт — да \$${value.waivedInsuranceUsd!.toStringAsFixed(2)}',
              zh: '保险费用由我们承担，最高 \$${value.waivedInsuranceUsd!.toStringAsFixed(2)}',
            ),
    EarlyPaymentBenefitType.bonusKg =>
      value.bonusKg == null
          ? tr(context, ru: 'Начисление после оплаты', zh: '付款后发放')
          : '+${value.bonusKg!.toStringAsFixed(3)} ${cargoInvoiceKg(context)}',
  };
}

String _earlyPaymentIdempotencyKey(
  String invoiceId,
  EarlyPaymentBenefitType type,
) {
  final random = Random.secure();
  final nonce = List<int>.generate(
    12,
    (_) => random.nextInt(256),
  ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  return 'early-payment:$invoiceId:${type.serverValue}:$nonce';
}

@visibleForTesting
bool canOpenInvoicePayment(InvoiceItem item) {
  final status = item.status.toLowerCase();
  return (status == 'unpaid' ||
          status == 'pending' ||
          status == 'processing') &&
      item.paymentSummary?.isFullyCovered != true;
}

@visibleForTesting
bool canOpenInvoiceBankQr(InvoiceItem item) {
  final status = item.status.toLowerCase();
  final isPayableStatus =
      status == 'unpaid' ||
      status == 'pending' ||
      status == 'processing' ||
      status == 'payment_review';
  if (!isPayableStatus) return false;

  final paymentSummary = item.paymentSummary;
  if (paymentSummary != null) {
    if (paymentSummary.isPartial) return true;
    if (paymentSummary.isFullyCovered || paymentSummary.isUnknown) return false;
  }

  final hasBankQrPayment =
      item.bankQrPaymentId != null ||
      item.activeTopUp?.isPayableBankQr == true ||
      item.paymentProvider == 'bank_qr' ||
      item.paymentMethod == 'bank_qr';
  return item.bankQrPaymentAvailable ||
      (status == 'processing' && hasBankQrPayment);
}

Future<bool> _requestInvoicePaymentStatus(
  BuildContext context,
  WidgetRef ref,
  InvoiceItem item,
) async {
  final currentOperatorStatus = ref
      .read(paymentOperatorStatusProvider)
      .asData
      ?.value;
  final operatorStatus =
      currentOperatorStatus ??
      await ref.read(paymentOperatorStatusProvider.future) ??
      PaymentOperatorStatus.workingFallback;
  if (!context.mounted) return false;
  if (operatorStatus.sleeping) {
    AppToast.show(
      context,
      tr(
        context,
        ru: 'Операторы оплаты сейчас отдыхают. Все способы оплаты временно недоступны.',
        zh: '支付客服当前休息中，所有支付方式暂时不可用。',
      ),
      isError: true,
    );
    return false;
  }

  final apiClient = ref.read(apiClientProvider);
  final activeCode = ref.read(activeClientCodeProvider);

  void invalidateInvoiceData() {
    if (activeCode != null) {
      ref.invalidate(invoicesListProvider(activeCode));
      ref.invalidate(invoiceDirectoryPageProvider);
      ref.invalidate(invoiceDirectoryProvider);
      ref.invalidate(invoicesDigestProvider(activeCode));
      ref.invalidate(invoicesCountProvider(activeCode));
    }
    ref.invalidate(invoiceByIdProvider(item.id));
  }

  try {
    await requestInvoicePayment(apiClient, item.id);
    if (context.mounted) {
      invalidateInvoiceData();
    }
    return true;
  } on DioException catch (error) {
    if (!context.mounted) return false;

    invalidateInvoiceData();
    final responseData = error.response?.data;
    final operatorsAreSleeping =
        responseData is Map &&
        responseData['reason'] == 'exchange_operators_sleeping';
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Text(
          operatorsAreSleeping
              ? tr(
                  context,
                  ru: 'Операторы оплаты сейчас отдыхают. Все способы оплаты временно недоступны.',
                  en: 'Payment staff are off duty. All payment methods are temporarily unavailable.',
                  be: 'Супрацоўнікі аддзела аплаты адпачываюць. Усе спосабы аплаты часова недаступныя.',
                  zh: '支付人员休息中，所有付款方式暂不可用。',
                )
              : tr(
                  context,
                  ru: 'Не удалось отправить счёт в обработку',
                  en: 'Could not submit the invoice for processing',
                  be: 'Не ўдалося перадаць рахунак на апрацоўку',
                  zh: '账单提交失败',
                ),
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.fixed,
      ),
    );
    return false;
  } catch (_) {
    if (!context.mounted) return false;
    invalidateInvoiceData();
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Text(
          tr(
            context,
            ru: 'Не удалось отправить счёт в обработку',
            en: 'Could not submit the invoice for processing',
            be: 'Не ўдалося перадаць рахунак на апрацоўку',
            zh: '账单提交失败',
          ),
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.fixed,
      ),
    );
    return false;
  }
}

class InvoicesScreen extends ConsumerStatefulWidget {
  final String? initialInvoiceId;
  final String? initialClientCode;
  final bool postDelivery;

  const InvoicesScreen({
    super.key,
    this.initialInvoiceId,
    this.initialClientCode,
    this.postDelivery = false,
  });

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  final ScrollController _scrollController = ScrollController();
  String? _selectedStatusCode; // null = "Все"
  String _query = '';
  String _serverQuery = '';
  int _loadedPages = 1;
  Timer? _searchDebounce;
  InvoiceDirectoryPage? _lastDirectoryPage;
  ({
    String clientCode,
    String search,
    String? status,
    int? clientId,
    String? domain,
  })?
  _lastDirectoryKey;

  final GlobalKey _invoicesListKey = GlobalKey();
  final GlobalKey _filtersKey = GlobalKey();
  final GlobalKey _firstInvoiceKey = GlobalKey();
  String? _handledInitialInvoiceId;
  String? _loadingInitialInvoiceId;
  InitialClientRoute _initialClientRoute = InitialClientRoute();

  @override
  void initState() {
    super.initState();
    // AppShell publishes the initial branch after layout. The first build
    // already requests the directory, so listen only for subsequent returns.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.listenManual<int>(activeShellBranchIndexProvider, (previous, next) {
        if (previous == next || next != ShellBranchIndex.invoices) return;
        final activeCode = ref.read(activeClientCodeProvider);
        if (activeCode != null) {
          ref.invalidate(invoicesListProvider(activeCode));
          ref.invalidate(invoiceDirectoryPageProvider);
          ref.invalidate(invoiceDirectoryProvider);
        }
        ref.invalidate(invoiceStatusesProvider);
      });
    });
  }

  @override
  void didUpdateWidget(covariant InvoicesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialInvoiceId != widget.initialInvoiceId ||
        oldWidget.initialClientCode != widget.initialClientCode) {
      _handledInitialInvoiceId = null;
      _loadingInitialInvoiceId = null;
      _initialClientRoute = InitialClientRoute();
    }
  }

  void _setQuery(String value) {
    setState(() => _query = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _serverQuery = value.trim();
        _loadedPages = 1;
      });
    });
  }

  void _scheduleInitialClientSwitch(String sourceCode, String targetCode) {
    final route = _initialClientRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          _initialClientRoute != route ||
          !route.matches(targetCode)) {
        return;
      }
      final activeCode = ref.read(activeClientCodeProvider);
      if (activeCode != sourceCode) {
        if (activeCode != targetCode) route.abandon();
        return;
      }
      await ref
          .read(clientCodesControllerProvider.notifier)
          .selectClient(targetCode);
    });
  }

  List<String> _availableClientCodes(String? requestedCode) {
    if (requestedCode == null || requestedCode.trim().isEmpty) return const [];
    return ref.read(clientCodesControllerProvider).asData?.value.codes ??
        const [];
  }

  bool _isCurrentInitialRoute(InitialClientRoute route, String clientCode) =>
      mounted &&
      _initialClientRoute == route &&
      route.matches(clientCode) &&
      ref.read(activeClientCodeProvider) == clientCode;

  void _maybeOpenInitialInvoice(List<InvoiceItem> items, String clientCode) {
    final route = _initialClientRoute;
    if (!route.matches(clientCode)) return;
    final invoiceId = widget.initialInvoiceId;
    if (invoiceId == null || invoiceId.isEmpty) return;
    if (_handledInitialInvoiceId == invoiceId) return;

    InvoiceItem? invoice;
    for (final item in items) {
      if (item.id == invoiceId || item.invoiceNumber == invoiceId) {
        invoice = item;
        break;
      }
    }
    if (invoice == null) {
      _loadInitialInvoiceFromApi(invoiceId, clientCode);
      return;
    }

    _handledInitialInvoiceId = invoiceId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isCurrentInitialRoute(route, clientCode)) return;
      _openInvoiceDetail(invoice!, clientCode);
    });
  }

  void _loadInitialInvoiceFromApi(String invoiceId, String clientCode) {
    if (_loadingInitialInvoiceId == invoiceId) return;
    _loadingInitialInvoiceId = invoiceId;
    final route = _initialClientRoute;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_isCurrentInitialRoute(route, clientCode)) return;
      // Bridge the lookup and the first frame of the sheet. A read alone
      // would leave the auto-disposed invoice without a listener in between.
      final lookup = ref.listenManual(
        invoiceByIdProvider(invoiceId).future,
        (_, _) {},
      );
      try {
        final invoice = await lookup.read();
        if (!_isCurrentInitialRoute(route, clientCode)) return;

        if (invoice == null) {
          _handledInitialInvoiceId = invoiceId;
          return;
        }

        final invoiceClientCode = invoice.clientCode;
        final requested = invoiceClientCode?.trim().toUpperCase();
        final targetCode = requested == clientCode.toUpperCase()
            ? null
            : _availableClientCodes(
                invoiceClientCode,
              ).where((code) => code.toUpperCase() == requested).firstOrNull;
        if (targetCode != null) {
          _loadingInitialInvoiceId = null;
          route.bind(targetCode);
          await ref
              .read(clientCodesControllerProvider.notifier)
              .selectClient(targetCode);
          return;
        }

        _handledInitialInvoiceId = invoiceId;
        _openInvoiceDetail(invoice, invoiceClientCode ?? clientCode);
        await WidgetsBinding.instance.endOfFrame;
      } catch (e) {
        debugPrint('[InvoicesScreen] Failed to open initial invoice: $e');
      } finally {
        lookup.close();
        if (mounted &&
            _initialClientRoute == route &&
            route.matches(clientCode)) {
          _loadingInitialInvoiceId = null;
        }
      }
    });
  }

  void _openInvoiceDetail(InvoiceItem item, String clientCode) {
    final referral = _invoiceBonusPreview(ref, item);
    final bonusBalance = referral?.referralKgBalance ?? 0;
    final maxBonusPct = referral?.maxBonusPercent ?? 0;

    final bonusPreview =
        bonusBalance > 0 && item.status.toLowerCase() == 'unpaid';

    showBlurredModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: bonusPreview ? const Color(0x54171611) : cargoPaymentScrim,
      backdropBlurSigma: bonusPreview ? 3 : 6,
      mobileBorderRadius: cargoPaymentRadius,
      builder: (sheetContext) => _InvoiceDetailSheet(
        item: item,
        clientCode: clientCode,
        bonusBalance: bonusBalance,
        maxBonusPercent: maxBonusPct,
        onPay: (currentItem) {
          Navigator.pop(sheetContext);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _goToPaymentChatFromDigest(currentItem);
          });
        },
        onBonusApplied: () {
          final activeCode = ref.read(activeClientCodeProvider);
          if (activeCode != null) {
            ref.invalidate(invoicesListProvider(activeCode));
            ref.invalidate(invoiceDirectoryPageProvider);
            ref.invalidate(invoiceDirectoryProvider);
          }
          ref.invalidate(referralProvider);
        },
      ),
    );
  }

  Future<void> _goToPaymentChatFromDigest(InvoiceItem item) async {
    if (!mounted) return;
    final paymentRequested = await _requestInvoicePaymentStatus(
      context,
      ref,
      item,
    );
    if (!paymentRequested || !mounted) return;

    final buffer = StringBuffer();
    buffer.writeln('💳 **Запрос на оплату счёта**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🆔 ID: ${item.id}');
    buffer.writeln('🔢 Номер: ${item.invoiceNumber}');
    buffer.writeln('📊 Статус: В обработке');
    buffer.writeln('');
    buffer.writeln('💵 К оплате: ${cargoInvoiceUsdAmount(item.totalCostUsd)}');
    if (item.totalCostCny > 0) {
      buffer.writeln(
        '🇨🇳 К оплате: ¥${formatCargoInvoiceAmount(item.totalCostCny)}',
      );
    }
    if (item.totalCostRub > 0) {
      buffer.writeln(
        '🇷🇺 К оплате: ${formatCargoInvoiceAmount(item.totalCostRub)} ₽',
      );
    }

    context.push(
      '/payment-chat',
      extra: {
        if (widget.postDelivery) 'postDelivery': true,
        'message': buffer.toString(),
        'invoiceId': item.id,
        'invoiceNumber': item.invoiceNumber,
        'amount': item.totalCostUsd,
        if (item.totalCostCny > 0) 'totalCostCny': item.totalCostCny,
        if (item.totalCostRub > 0) 'totalCostRub': item.totalCostRub,
        if (item.clientRubRate != null) 'clientRubRate': item.clientRubRate,
        if (item.clientYuanRate != null) 'clientYuanRate': item.clientYuanRate,
      },
    );
  }

  Future<void> _showInvoiceFiltersSheet(List<InvoiceStatus> statuses) async {
    final result = await showBlurredModalBottomSheet<_InvoiceFiltersResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: cargoPaymentScrim,
      backdropBlurSigma: 6,
      mobileBorderRadius: cargoPaymentRadius,
      builder: (sheetContext) => _InvoiceFiltersSheet(
        selectedStatusCode: _selectedStatusCode,
        statuses: statuses,
      ),
    );

    if (result == null || !mounted) return;
    setState(() {
      _selectedStatusCode = result.statusCode;
      _loadedPages = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final clientCode = ref.watch(activeClientCodeProvider);
    ref.listen<String?>(
      activeClientCodeProvider,
      _initialClientRoute.onClientChanged,
    );
    if (clientCode == null) {
      return EmptyState(
        icon: Icons.badge_outlined,
        title: tr(
          context,
          ru: 'Выберите код клиента',
          en: 'Select client code',
          be: 'Выберыце код кліента',
          zh: '选择客户端代码',
        ),
        message: tr(
          context,
          ru: 'Чтобы увидеть счета, сначала выберите или добавьте код клиента.',
          en: 'To see the invoices, select or add the client code first.',
          be: 'Каб убачыць рахункі, спачатку абярыце або дадайце код кліента.',
          zh: '查看账单,首先选择或添加客户代码。',
        ),
      );
    }
    if (!_initialClientRoute.isResolved) {
      final requestedCode = widget.initialClientCode;
      final switchTarget = _initialClientRoute.resolve(
        activeCode: clientCode,
        requestedCode: requestedCode,
        codes: _availableClientCodes(requestedCode),
      );
      if (switchTarget != null) {
        _scheduleInitialClientSwitch(clientCode, switchTarget);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: AppSkeleton(
            kind: SkeletonKind.detail,
            post: widget.postDelivery,
          ),
        );
      }
    }

    if (widget.postDelivery) {
      return PostInvoiceContent(
        invoiceId: widget.initialInvoiceId,
        activeCode: clientCode,
        builder: (item) => _InvoiceDetailSheet(
          postDelivery: true,
          item: item,
          clientCode: clientCode,
          bonusBalance: 0,
          maxBonusPercent: 0,
          onPay: _goToPaymentChatFromDigest,
          onBonusApplied: () {
            ref.invalidate(invoicesListProvider(clientCode));
            ref.invalidate(invoiceDirectoryPageProvider);
            ref.invalidate(invoiceDirectoryProvider);
          },
        ),
      );
    }
    final directoryQuery = (
      clientCode: clientCode,
      search: _serverQuery,
      status: _selectedStatusCode,
      pages: _loadedPages,
    );
    final requestAsync = ref.watch(invoiceDirectoryProvider(directoryQuery));
    final identity = ref.watch(
      authProvider.select((state) => (state.clientId, state.userDomain)),
    );
    final directoryKey = (
      clientCode: clientCode,
      search: _serverQuery,
      status: _selectedStatusCode,
      clientId: identity.$1,
      domain: identity.$2,
    );
    AsyncValue<InvoiceDirectoryPage> invoicesAsync = requestAsync;
    if (requestAsync.asData?.value case final page?) {
      _lastDirectoryPage = page;
      _lastDirectoryKey = directoryKey;
    } else if (_lastDirectoryKey == directoryKey &&
        _lastDirectoryPage != null) {
      invoicesAsync = AsyncData(_lastDirectoryPage!);
    }
    final statusesAsync = ref.watch(invoiceStatusesProvider);
    final bottomPad = AppLayout.bottomBarObstruction(context) + 2;
    final topPad = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) - 3;

    Future<void> onRefresh() async {
      debugPrint('[Invoices] pull-to-refresh triggered');
      ref.invalidate(invoicesListProvider(clientCode));
      ref.invalidate(invoiceDirectoryPageProvider);
      ref.invalidate(invoiceDirectoryProvider);
      ref.invalidate(invoiceStatusesProvider);
      await ref.read(invoiceDirectoryProvider(directoryQuery).future);
      debugPrint('[Invoices] pull-to-refresh completed');
    }

    final List<InvoiceStatus> dbStatuses = statusesAsync.when(
      data: (statuses) => statuses,
      loading: () => <InvoiceStatus>[],
      error: (_, _) => <InvoiceStatus>[],
    );

    // Keep the focused search field mounted while a new query is pending.
    // Only a cache with the exact account/query key may supply previous rows.
    Widget buildDirectory(InvoiceDirectoryPage page) {
      final items = page.items;
      if (invoicesAsync.hasValue) {
        _maybeOpenInitialInvoice(items, clientCode);
      }
      final filtered = items;
      final firstPayableIndex = filtered.indexWhere(canOpenInvoicePayment);

      return TutorialScreenWrapper(
        screenKey: 'invoices',
        steps: [
          TutorialStep(
            icon: Icons.receipt_long_rounded,
            title: tr(
              context,
              ru: 'Счета на оплату',
              en: 'Invoices to pay',
              be: 'Рахункі на аплату',
              zh: '支付账单',
            ),
            description: tr(
              context,
              ru: 'Счёт выставляется после взвешивания посылок на складе в России. Здесь указан точный итог к оплате.',
              en: 'The invoice is posted after weighing the packages at the warehouse in Russia, and the exact result for payment is given here.',
              be: 'Рахунак выстаўляецца пасля ўзважвання пасылак на складзе ў Расіі. Тут паказаны дакладны вынік да аплаты.',
              zh: '账单是在对俄罗斯仓库的货包进行权衡之后贴出,付款的确切结果在此列出。',
            ),
            targetKey: _invoicesListKey,
          ),
          TutorialStep(
            icon: Icons.info_rounded,
            title: tr(
              context,
              ru: 'Статус счёта',
              en: 'Invoice status',
              be: 'Статус рахунку',
              zh: '账单状况',
            ),
            description: tr(
              context,
              ru: '«Требует оплаты» — необходимо оплатить, посылка ждёт. «Оплачен» — посылка уже передана в доставку.',
              en: '"Requires payment," you have to pay, the package is waiting. "Pilled", the package is already on delivery.',
              be: '«Патрабуе аплаты» - неабходна аплаціць, пасылка чакае. «Аплачаны» - пасылка ўжо перададзена ў дастаўку.',
              zh: '"要求付款",你必须支付,包裹正在等待。"请",包裹已经在交货了。',
            ),
            targetKey: _firstInvoiceKey,
          ),
          TutorialStep(
            icon: Icons.filter_alt_rounded,
            title: tr(
              context,
              ru: 'Фильтр и поиск',
              en: 'Filter and Search',
              be: 'Фільтр і пошук',
              zh: '筛选和搜索',
            ),
            description: tr(
              context,
              ru: 'Фильтруйте счета по статусу или ищите по номеру. Актуально когда счетов накопилось много.',
              en: 'Filter the status invoices or look for the number.',
              be: 'Фільтруйце рахункі па статусе або шукайце па нумары. Актуальна калі рахункаў назапасілася шмат.',
              zh: '过滤状态账单或查找数字。',
            ),
            targetKey: _filtersKey,
          ),
          TutorialStep(
            icon: Icons.payment_rounded,
            title: tr(
              context,
              ru: 'Оплатить счёт',
              en: 'Pay invoice',
              be: 'Аплаціць рахунак',
              zh: '付款账单',
            ),
            description: tr(
              context,
              ru: 'Нажмите на счёт → откроется карточка с деталями. Кнопка «Оплатить» открывает выбор способа оплаты.',
              en: 'Tap an invoice for details. Tap “Pay” to choose a payment method.',
              be: 'Націсніце на рахунак, каб адкрыць падрабязнасці. Кнопка «Аплаціць» адкрывае выбар спосабу аплаты.',
              zh: '点击账单查看详情，再点击“付款”选择支付方式。',
            ),
            targetKey: _firstInvoiceKey,
          ),
          TutorialStep(
            icon: Icons.redeem_rounded,
            title: tr(
              context,
              ru: 'Бонусные килограммы',
              en: 'Bonus kilograms',
              be: 'Бонусныя кілаграмы',
              zh: '奖金公斤',
            ),
            description: tr(
              context,
              ru: 'Если у вас есть бонусный вес из реферальной программы — нажмите «Применить бонус» перед оплатой. Он вычтется из суммы счёта.',
              en: 'If you earned bonus weight through referrals, tap “Apply bonus” before paying to reduce the invoice total.',
              be: 'Калі ёсць бонусная вага з рэферальнай праграмы, націсніце «Ужыць бонус» перад аплатай. Сума рахунку зменшыцца.',
              zh: '如有推荐奖励重量，付款前请点击“使用奖励”抵扣账单金额。',
            ),
            targetKey: _firstInvoiceKey,
          ),
        ],
        child: Stack(
          children: [
            AppRefreshIndicator(
              onRefresh: onRefresh,
              child: ListView.builder(
                controller: _scrollController,
                key: _invoicesListKey,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, topPad, 16, bottomPad),
                addAutomaticKeepAlives: false,
                addSemanticIndexes: false,
                itemCount: filtered.isEmpty
                    ? 4
                    : filtered.length + 3 + (page.hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return WidePageHeaderScope.isVisible(context)
                        ? const SizedBox.shrink()
                        : const _InvoicesHeroHeader();
                  }
                  if (index == 1) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _InvoiceControlsCard(
                        filtersKey: _filtersKey,
                        isFilterActive: _selectedStatusCode != null,
                        query: _query,
                        onFilterTap: () => _showInvoiceFiltersSheet(dbStatuses),
                        onQueryChanged: _setQuery,
                        onClear: () => _setQuery(''),
                      ),
                    );
                  }
                  if (index == 2) {
                    final status = _selectedStatusCode;
                    return Padding(
                      padding: EdgeInsets.only(
                        top: 14,
                        bottom: status == null ? 0 : 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          if (status != null)
                            OutlinedButton(
                              style: CargoDesign(context)
                                  .outline(
                                    fill: CargoDesign(context).muted,
                                    radius: 8,
                                    height: 33,
                                  )
                                  .copyWith(
                                    side: const WidgetStatePropertyAll(
                                      BorderSide.none,
                                    ),
                                  ),
                              onPressed: () => setState(() {
                                _selectedStatusCode = null;
                                _loadedPages = 1;
                              }),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 8,
                                children: [
                                  Flexible(
                                    child: Text(
                                      cargoInvoiceStatus(context, status).$1,
                                    ),
                                  ),
                                  CargoIcon(
                                    'catalogClose',
                                    width: 18,
                                    color: CargoDesign(context).ink,
                                  ),
                                ],
                              ),
                            ),
                          if (requestAsync.hasError && filtered.isNotEmpty)
                            TextButton.icon(
                              onPressed: onRefresh,
                              icon: const Icon(Icons.refresh),
                              label: Text(
                                tr(
                                  context,
                                  ru: 'Не удалось обновить счета. Повторить',
                                  zh: '无法刷新账单，点击重试',
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }
                  if (filtered.isEmpty) {
                    if (requestAsync.isLoading) {
                      return const Column(
                        spacing: 10,
                        children: [
                          InvoiceListPlaceholder(),
                          InvoiceListPlaceholder(),
                          InvoiceListPlaceholder(),
                        ],
                      );
                    }
                    if (requestAsync.hasError) {
                      final info = ErrorUtils.getErrorInfo(requestAsync.error!);
                      final offline = info.icon == Icons.wifi_off_rounded;
                      final timeout = info.icon == Icons.access_time_rounded;
                      return InvoiceListMessage(
                        error: true,
                        icon: timeout
                            ? Icons.schedule_rounded
                            : Icons.error_outline_rounded,
                        title: offline
                            ? tr(
                                context,
                                ru: 'Нет подключения к интернету',
                                zh: '无网络连接',
                              )
                            : timeout
                            ? tr(
                                context,
                                ru: 'Сервер не ответил вовремя',
                                zh: '服务器响应超时',
                              )
                            : tr(
                                context,
                                ru: 'Не удалось загрузить счета',
                                zh: '无法加载账单',
                              ),
                        message: offline
                            ? tr(
                                context,
                                ru: 'Проверьте сеть и попробуйте снова.',
                                zh: '请检查网络后重试。',
                              )
                            : tr(
                                context,
                                ru: 'Попробуйте загрузить их ещё раз.',
                                zh: '请重新加载账单。',
                              ),
                        actionLabel: tr(context, ru: 'Повторить', zh: '重试'),
                        onAction: onRefresh,
                      );
                    }
                    final filteredList =
                        _query.isNotEmpty || _selectedStatusCode != null;
                    return InvoiceListMessage(
                      icon: filteredList
                          ? Icons.search_rounded
                          : Icons.receipt_long_outlined,
                      title: filteredList
                          ? tr(context, ru: 'Ничего не найдено', zh: '没有找到结果')
                          : tr(context, ru: 'Счетов пока нет', zh: '暂无账单'),
                      message: filteredList
                          ? tr(
                              context,
                              ru: 'Проверьте номер счёта или измените фильтр.',
                              zh: '请检查账单编号或修改筛选条件。',
                            )
                          : tr(
                              context,
                              ru: 'Выставленные счета появятся здесь.',
                              zh: '开具的账单会显示在这里。',
                            ),
                      actionLabel: tr(
                        context,
                        ru: 'Сбросить поиск и фильтр',
                        zh: '重置搜索和筛选',
                      ),
                      onAction: filteredList
                          ? () {
                              _setQuery('');
                              setState(() {
                                _selectedStatusCode = null;
                                _loadedPages = 1;
                              });
                            }
                          : null,
                    );
                  }

                  final invoiceIndex = index - 3;
                  if (invoiceIndex == filtered.length) {
                    return TextButton.icon(
                      onPressed: requestAsync.isLoading
                          ? null
                          : () {
                              if (requestAsync.hasError) {
                                ref.invalidate(invoiceDirectoryPageProvider);
                                ref.invalidate(invoiceDirectoryProvider);
                              } else {
                                setState(() => _loadedPages++);
                              }
                            },
                      icon: const Icon(Icons.expand_more),
                      label: Text(
                        requestAsync.hasError
                            ? tr(
                                context,
                                ru: 'Не удалось загрузить следующую страницу. Повторить',
                                zh: '无法加载下一页，重试',
                              )
                            : tr(
                                context,
                                ru: 'Загрузить ещё · ${items.length} из ${page.total}',
                                en: 'Load another · ${items.length} out of ${page.total}',
                                be: 'Загрузіць яшчэ · ${items.length} з ${page.total}',
                                zh: '加载更多 · ${items.length}/${page.total}',
                              ),
                      ),
                    );
                  }
                  final invoiceTile = ClientInvoiceTile(
                    item: filtered[invoiceIndex],
                    clientCode: clientCode,
                    trainingTarget: invoiceIndex == 0,
                    trainingPayableTarget: invoiceIndex == firstPayableIndex,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: invoiceIndex == 0
                        ? KeyedSubtree(
                            key: _firstInvoiceKey,
                            child: invoiceTile,
                          )
                        : invoiceTile,
                  );
                },
              ),
            ),
            ScrollToTopButton(controller: _scrollController),
          ],
        ),
      );
    }

    return buildDirectory(
      invoicesAsync.asData?.value ??
          const InvoiceDirectoryPage(items: [], total: 0, hasMore: false),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }
}

class _InvoicesHeroHeader extends StatelessWidget {
  const _InvoicesHeroHeader();

  @override
  Widget build(BuildContext context) => Text(
    tr(context, ru: 'Счета', zh: '账单'),
    style: CargoDesign(context).text(30, FontWeight.w800, lineHeight: 36),
  );
}

class _InvoiceControlsCard extends StatelessWidget {
  const _InvoiceControlsCard({
    required this.filtersKey,
    required this.isFilterActive,
    required this.query,
    required this.onFilterTap,
    required this.onQueryChanged,
    required this.onClear,
  });

  final GlobalKey filtersKey;
  final bool isFilterActive;
  final String query;
  final VoidCallback onFilterTap;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = tr(context, ru: 'Фильтр', zh: '筛选');
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: _InvoiceSearchField(
            query: query,
            onChanged: onQueryChanged,
            onClear: onClear,
          ),
        ),
        Tooltip(
          message: label,
          child: OutlinedButton(
            key: filtersKey,
            style: design
                .outline(
                  radius: 13,
                  fill: isFilterActive ? design.muted : design.surface,
                )
                .copyWith(
                  minimumSize: const WidgetStatePropertyAll(Size(94, 44)),
                ),
            onPressed: onFilterTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                CargoIcon('invoiceFilter', width: 16, color: design.ink),
                Text(
                  label,
                  style: design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InvoiceSearchField extends StatefulWidget {
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _InvoiceSearchField({
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  @override
  State<_InvoiceSearchField> createState() => _InvoiceSearchFieldState();
}

class _InvoiceSearchFieldState extends State<_InvoiceSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _InvoiceSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query && _controller.text != widget.query) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSearchField(
      controller: _controller,
      hintText: tr(context, ru: 'Номер счёта', zh: '账单编号'),
      cargo: true,
      height: 46,
      cargoIcon: 'invoiceSearch',
      onChanged: (value) {
        setState(() {});
        widget.onChanged(value);
      },
      onClear: () {
        setState(() {});
        widget.onClear();
      },
    );
  }
}

class _InvoiceSectionCard extends StatelessWidget {
  const _InvoiceSectionCard({
    required this.title,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Text(title, style: design.text(17, FontWeight.w800, lineHeight: 22)),
        Container(
          decoration: design.box(color: cargoInvoiceInset(context), radius: 12),
          padding: padding,
          child: child,
        ),
      ],
    );
  }
}

class _InvoicePrimaryButton extends StatelessWidget {
  const _InvoicePrimaryButton({
    required this.label,
    this.icon,
    this.cargoIcon,
    required this.onTap,
  });
  final String label;
  final IconData? icon;
  final String? cargoIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: design.filled().copyWith(
          textStyle: WidgetStatePropertyAll(
            design.text(14, FontWeight.w800, lineHeight: 18),
          ),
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
        ),
        onPressed: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            if (icon case final glyph?) Icon(glyph, size: 18),
            if (cargoIcon case final svg?)
              CargoIcon(svg, width: 18, color: design.onAccent),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class _InvoiceSecondaryButton extends StatelessWidget {
  const _InvoiceSecondaryButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: design.outline(radius: 12, height: 48),
        onPressed: onTap,
        child: Text(
          label,
          style: design.text(14, FontWeight.w800, lineHeight: 18),
        ),
      ),
    );
  }
}

class _InvoiceFiltersResult {
  final String? statusCode;

  const _InvoiceFiltersResult(this.statusCode);
}

class _InvoiceFiltersSheet extends StatefulWidget {
  const _InvoiceFiltersSheet({
    required this.selectedStatusCode,
    required this.statuses,
  });

  final String? selectedStatusCode;
  final List<InvoiceStatus> statuses;

  @override
  State<_InvoiceFiltersSheet> createState() => _InvoiceFiltersSheetState();
}

class _InvoiceFiltersSheetState extends State<_InvoiceFiltersSheet> {
  late String? _statusCode = widget.selectedStatusCode;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final options = [
      ('unpaid', 'Ожидает оплаты'),
      ('processing', 'В обработке'),
      ('payment_review', 'На проверке'),
      ('paid', 'Оплачен'),
      ('cancelled', 'Отменён'),
    ];
    final supported = options.map((option) => option.$1).toSet();
    final custom = widget.statuses
        .where(
          (status) =>
              !supported.contains(status.code) &&
              status.code != 'draft' &&
              status.code != 'pending',
        )
        .map((status) => (status.code, status.nameRu));
    final rows = [
      (null, tr(context, ru: 'Все статусы', zh: '全部状态')),
      ...options,
      ...custom,
    ];
    return CargoPaymentSheet(
      title: tr(context, ru: 'Фильтр счетов', zh: '筛选账单'),
      footer: Row(
        spacing: 8,
        children: [
          Expanded(
            child: _InvoiceSecondaryButton(
              label: tr(context, ru: 'Сбросить', zh: '重置'),
              onTap: () =>
                  Navigator.pop(context, const _InvoiceFiltersResult(null)),
            ),
          ),
          Expanded(
            child: _InvoicePrimaryButton(
              label: tr(context, ru: 'Применить', zh: '应用'),
              onTap: () =>
                  Navigator.pop(context, _InvoiceFiltersResult(_statusCode)),
            ),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: design.box(color: design.inset, radius: 14),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 10,
                  endIndent: 10,
                  color: design.border,
                ),
              Builder(
                builder: (context) {
                  final (code, label) = rows[i];
                  final selected = code == _statusCode;
                  final info = code == null
                      ? null
                      : cargoInvoiceStatus(context, code, fallback: label);
                  return Semantics(
                    selected: selected,
                    child: Material(
                      color: selected ? design.muted : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _statusCode = code),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 43),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Row(
                              spacing: 9,
                              children: [
                                if (info == null)
                                  CargoIcon(
                                    'invoiceFilter',
                                    color: design.ink,
                                    width: 16,
                                  )
                                else
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: info.$2,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const SizedBox.square(dimension: 7),
                                  ),
                                Expanded(
                                  child: Text(
                                    info?.$1 ?? label,
                                    style: design.text(
                                      15,
                                      selected
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      lineHeight: 20,
                                    ),
                                  ),
                                ),
                                CargoPaymentRadio(selected: selected),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InvoiceDetailSummaryCard extends StatelessWidget {
  const _InvoiceDetailSummaryCard({
    required this.item,
    required this.payable,
    this.showUsd = true,
  });
  final InvoiceItem item;
  final bool payable;
  final bool showUsd;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final method = item.paymentMethod;
    final methodLabel = switch (method) {
      'bank_qr' => tr(context, ru: 'Рубли · банковский QR', zh: '卢布 · 银行二维码'),
      'usdt_trc20' ||
      'alipay' ||
      'wechat' ||
      'manager' => invoicePaymentMethodLabel(context, method!, action: false),
      _ => null,
    };
    return Container(
      decoration: design.box(
        color: cargoInvoiceInset(context),
        radius: 15,
        raised: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
            child: Column(
              spacing: 6,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showUsd) ...[
                  Text(
                    payable
                        ? tr(context, ru: 'К оплате', zh: '应付金额')
                        : tr(context, ru: 'Сумма счёта', zh: '账单金额'),
                    style: design.text(
                      13,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: 17,
                    ),
                  ),
                  TrainingTarget(
                    id: 'invoice.amount',
                    child: Text(
                      cargoInvoiceUsdAmount(item.totalCostUsd),
                      style: design.text(39, FontWeight.w800, lineHeight: 43),
                    ),
                  ),
                ],
                Container(
                  decoration: BoxDecoration(
                    color: design.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  child: Row(
                    spacing: 8,
                    children: [
                      if (item.totalCostRub > 0 || item.totalCostCny <= 0)
                        Expanded(
                          child: _InvoiceSmallAmount(
                            label: tr(
                              context,
                              ru: 'Стоимость в рублях',
                              zh: '卢布金额',
                            ),
                            value: item.totalCostRub > 0
                                ? '${formatCargoInvoiceAmount(item.totalCostRub)} ₽'
                                : '—',
                          ),
                        ),
                      if (item.totalCostCny > 0) ...[
                        if (item.totalCostRub > 0)
                          Container(width: 1, height: 30, color: design.border),
                        Expanded(
                          child: _InvoiceSmallAmount(
                            label: tr(
                              context,
                              ru: 'Стоимость в юанях',
                              zh: '人民币金额',
                            ),
                            value:
                                '${formatCargoInvoiceAmount(item.totalCostCny)} ¥',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (methodLabel != null || payable) ...[
            CargoPerforation(
              background: design.surface,
              height: 10,
              lineInset: 13,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Способ оплаты', zh: '付款方式'),
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 18,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      methodLabel ?? tr(context, ru: 'Не выбран', zh: '未选择'),
                      textAlign: TextAlign.right,
                      style: design.text(14, FontWeight.w700, lineHeight: 19),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InvoiceSmallAmount extends StatelessWidget {
  const _InvoiceSmallAmount({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: design.text(
            12,
            FontWeight.w600,
            color: design.secondary,
            lineHeight: 16,
          ),
        ),
        Text(value, style: design.text(15, FontWeight.w800, lineHeight: 20)),
      ],
    );
  }
}

class ClientInvoiceTile extends ConsumerStatefulWidget {
  final InvoiceItem item;
  final String clientCode;
  final bool trainingTarget;
  final bool trainingPayableTarget;
  final Widget Function(VoidCallback openDetails)? detailTriggerBuilder;

  const ClientInvoiceTile({
    super.key,
    required this.item,
    required this.clientCode,
    this.trainingTarget = false,
    this.trainingPayableTarget = false,
    this.detailTriggerBuilder,
  });

  @override
  ConsumerState<ClientInvoiceTile> createState() => ClientInvoiceTileState();
}

class ClientInvoiceTileState extends ConsumerState<ClientInvoiceTile> {
  bool _isNavigatingToPayment = false;

  void _openDetail(BuildContext context) {
    final referral = _invoiceBonusPreview(ref, widget.item);
    final bonusBalance = referral?.referralKgBalance ?? 0;
    final maxBonusPct = referral?.maxBonusPercent ?? 0;
    final bonusPreview =
        bonusBalance > 0 && widget.item.status.toLowerCase() == 'unpaid';

    showBlurredModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: bonusPreview ? const Color(0x54171611) : cargoPaymentScrim,
      backdropBlurSigma: bonusPreview ? 3 : 6,
      mobileBorderRadius: cargoPaymentRadius,
      builder: (sheetContext) => _InvoiceDetailSheet(
        item: widget.item,
        clientCode: widget.clientCode,
        bonusBalance: bonusBalance,
        maxBonusPercent: maxBonusPct,
        onPay: (currentItem) {
          Navigator.pop(sheetContext);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _goToPayment(context, currentItem);
          });
        },
        onBonusApplied: () {
          final clientCode = ref.read(activeClientCodeProvider);
          if (clientCode != null) {
            ref.invalidate(invoicesListProvider(clientCode));
            ref.invalidate(invoiceDirectoryPageProvider);
            ref.invalidate(invoiceDirectoryProvider);
          }
          ref.invalidate(referralProvider);
        },
      ),
    );
  }

  Future<void> _goToPayment(BuildContext context, InvoiceItem item) async {
    if (_isNavigatingToPayment) return;
    _isNavigatingToPayment = true;

    final paymentRequested = await _requestInvoicePaymentStatus(
      context,
      ref,
      item,
    );
    if (!paymentRequested) {
      if (mounted) setState(() => _isNavigatingToPayment = false);
      return;
    }
    if (!mounted) return;

    // Ensure payment TG config is loaded before navigating
    String? paymentTgUsername = ref
        .read(paymentTgUsernameProvider)
        .whenOrNull(data: (v) => v);
    if (paymentTgUsername == null) {
      try {
        paymentTgUsername = await ref.read(paymentTgUsernameProvider.future);
      } catch (_) {}
      if (!mounted) return;
    }
    if (paymentTgUsername != null && paymentTgUsername.isNotEmpty) {
      final text = Uri.encodeComponent(
        'Добрый день! Хочу оплатить счет ${item.invoiceNumber}',
      );
      final tgUrl = 'tg://resolve?domain=$paymentTgUsername&text=$text';
      final webUrl = 'https://t.me/$paymentTgUsername';

      launchUrl(Uri.parse(tgUrl), mode: LaunchMode.externalApplication)
          .then((_) {
            if (mounted) setState(() => _isNavigatingToPayment = false);
          })
          .catchError((_) {
            launchUrl(
              Uri.parse(webUrl),
              mode: LaunchMode.externalApplication,
            ).whenComplete(() {
              if (mounted) setState(() => _isNavigatingToPayment = false);
            });
          });
      return;
    }

    // Fallback: in-app payment chat
    if (!context.mounted) return;
    _goToPaymentChat(context);
  }

  void _goToPaymentChat(BuildContext context) {
    if (!mounted) return;
    final item = widget.item;
    final buffer = StringBuffer();
    buffer.writeln('💳 **Запрос на оплату счёта**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🆔 ID: ${item.id}');
    buffer.writeln('🔢 Номер: ${item.invoiceNumber}');
    buffer.writeln('📊 Статус: В обработке');
    buffer.writeln('');
    buffer.writeln('💵 К оплате: ${cargoInvoiceUsdAmount(item.totalCostUsd)}');
    if (item.totalCostCny > 0) {
      buffer.writeln(
        '🇨🇳 К оплате: ¥${formatCargoInvoiceAmount(item.totalCostCny)}',
      );
    }
    if (item.totalCostRub > 0) {
      buffer.writeln(
        '🇷🇺 К оплате: ${formatCargoInvoiceAmount(item.totalCostRub)} ₽',
      );
    }
    if (item.clientRubRate != null ||
        item.clientCnyRubRate != null ||
        item.clientYuanRate != null) {
      buffer.writeln('');
      if (item.clientRubRate != null) {
        buffer.writeln(
          '📈 Курс \$/₽: ${item.clientRubRate!.toStringAsFixed(2)}',
        );
      }
      if (item.clientCnyRubRate != null) {
        buffer.writeln(
          '📈 Курс RMB/₽: ${item.clientCnyRubRate!.toStringAsFixed(4)}',
        );
      } else if (item.clientYuanRate != null) {
        buffer.writeln(
          '📈 Курс \$/¥: ${item.clientYuanRate!.toStringAsFixed(2)}',
        );
      }
    }

    context
        .push(
          '/payment-chat',
          extra: {
            'message': buffer.toString(),
            'invoiceId': item.id,
            'invoiceNumber': item.invoiceNumber,
            'amount': item.totalCostUsd,
            if (item.totalCostCny > 0) 'totalCostCny': item.totalCostCny,
            if (item.totalCostRub > 0) 'totalCostRub': item.totalCostRub,
            if (item.clientRubRate != null) 'clientRubRate': item.clientRubRate,
            if (item.clientYuanRate != null)
              'clientYuanRate': item.clientYuanRate,
          },
        )
        .whenComplete(() {
          if (mounted) {
            setState(() => _isNavigatingToPayment = false);
            // Обновляем список счетов после возврата из чата оплаты
            final clientCode = ref.read(activeClientCodeProvider);
            if (clientCode != null) {
              ref.invalidate(invoicesListProvider(clientCode));
              ref.invalidate(invoiceDirectoryPageProvider);
              ref.invalidate(invoiceDirectoryProvider);
            }
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    void openDetail() => _openDetail(context);
    if (widget.detailTriggerBuilder case final builder?) {
      return builder(openDetail);
    }

    final design = CargoDesign(context);
    final status = cargoInvoiceListStatus(context, item);
    final dateText = cargoInvoiceListDate(context, item);

    final corners = design.corners(17, 24);
    final ticket = Material(
      color: design.surface,
      borderOnForeground: design.bubble,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        onTap: openDetail,
        borderRadius: corners,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 49),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: TrainingTarget(
                          id: widget.trainingTarget
                              ? 'invoice.open'
                              : 'invoice.open.${item.id}',
                          onActivate: openDetail,
                          child: TrainingTarget(
                            id: widget.trainingPayableTarget
                                ? 'invoice.open-payable'
                                : 'invoice.open-payable.${item.id}',
                            onActivate: openDetail,
                            child: Text(
                              item.invoiceNumber,
                              style: design.text(
                                19,
                                FontWeight.w800,
                                lineHeight: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .49,
                        ),
                        child: CargoInvoiceStatus(status),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            CargoPerforation(
              background: design.background,
              height: 10,
              strokeWidth: 1,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          dateText,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .60,
                        ),
                        child: Text(
                          cargoInvoiceUsdAmount(item.totalCostUsd),
                          textAlign: TextAlign.right,
                          style: design.text(
                            27,
                            FontWeight.w800,
                            lineHeight: 32,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (item.earlyPaymentBenefit case final benefit?)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: EarlyPaymentBenefitPill(benefit: benefit),
                ),
              ),
          ],
        ),
      ),
    );
    return design.withCardShadow(ticket);
  }
}

class EarlyPaymentBenefitPill extends StatefulWidget {
  final EarlyPaymentBenefit benefit;

  const EarlyPaymentBenefitPill({super.key, required this.benefit});

  @override
  State<EarlyPaymentBenefitPill> createState() =>
      _EarlyPaymentBenefitPillState();
}

class _EarlyPaymentBenefitPillState extends State<EarlyPaymentBenefitPill> {
  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    _scheduleExpiry();
  }

  @override
  void didUpdateWidget(covariant EarlyPaymentBenefitPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.benefit.expiresAt != widget.benefit.expiresAt ||
        oldWidget.benefit.selectedType != widget.benefit.selectedType) {
      _scheduleExpiry();
    }
  }

  void _scheduleExpiry() {
    _expiryTimer?.cancel();
    if (widget.benefit.selectedType != null ||
        !widget.benefit.isSelectionWindowOpen) {
      return;
    }
    _expiryTimer = Timer(
      widget.benefit.timeUntilSelectionCloses +
          const Duration(milliseconds: 25),
      () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final benefit = widget.benefit;
    final selectedType = benefit.selectedType;
    final label = selectedType == null
        ? !benefit.isSelectionWindowOpen ||
                  benefit.state == EarlyPaymentBenefitState.expired
              ? tr(context, ru: 'Бонус истёк', zh: '优惠已过期')
              : benefit.state == EarlyPaymentBenefitState.cancelled
              ? tr(context, ru: 'Предложение отменено', zh: '优惠已取消')
              : benefit.state == EarlyPaymentBenefitState.reversed
              ? tr(context, ru: 'Бонус отменён', zh: '优惠已撤销')
              : tr(context, ru: 'Выберите бонус', zh: '选择优惠')
        : _earlyPaymentBenefitTitle(context, selectedType);
    final design = CargoDesign(context);
    final accent =
        !benefit.isSelectionWindowOpen ||
            benefit.state == EarlyPaymentBenefitState.expired ||
            benefit.state == EarlyPaymentBenefitState.cancelled ||
            benefit.state == EarlyPaymentBenefitState.reversed
        ? design.secondary
        : design.accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: design.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.card_giftcard_rounded, size: 14, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: accent,
                fontFamily: 'Gilroy',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EarlyPaymentBenefitCard extends StatelessWidget {
  final EarlyPaymentBenefit benefit;
  final bool selecting;
  final VoidCallback? onChoose;

  const EarlyPaymentBenefitCard({
    super.key,
    required this.benefit,
    required this.selecting,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    final selectedOption = benefit.selectedOption;
    final options = selectedOption != null
        ? <EarlyPaymentBenefitOption>[selectedOption]
        : benefit.isSelectionWindowOpen
        ? benefit.options.where((option) => option.enabled).toList()
        : const <EarlyPaymentBenefitOption>[];
    final deadline = benefit.expiresAt;

    return _InvoiceSectionCard(
      padding: const EdgeInsets.all(11),
      title: tr(context, ru: 'Бонус за быструю оплату', zh: '快速付款优惠'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _earlyPaymentBenefitStateText(context, benefit),
            style: TextStyle(
              color: context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 13.5,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (deadline != null &&
              benefit.isSelectionWindowOpen &&
              (benefit.state == EarlyPaymentBenefitState.available ||
                  benefit.state ==
                      EarlyPaymentBenefitState.selectionRequired)) ...[
            const SizedBox(height: 6),
            Text(
              benefit.hasTimelyEvidence
                  ? tr(
                      context,
                      ru: 'Чек загружен вовремя. Выберите бонус до ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      en: 'The receipt is loaded in time. Select the bonus to ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      be: 'Чак загружаны своечасова. Выберыце бонус да ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      zh: '付款凭证已按时上传，请在 ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())} 前选择优惠',
                    )
                  : tr(
                      context,
                      ru: 'Выбор доступен до ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      en: 'Choice available up to ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      be: 'Выбар даступны да ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                      zh: '可选择至 ${DateFormat('dd.MM.yyyy HH:mm').format(deadline.toLocal())}',
                    ),
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (options.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...options.map(
              (option) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: _EarlyPaymentBenefitOptionSummary(option: option),
              ),
            ),
          ],
          if (onChoose != null) ...[
            const SizedBox(height: 4),
            _InvoicePrimaryButton(
              label: selecting
                  ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                  : tr(context, ru: 'Выбрать бонус', zh: '选择优惠'),
              icon: Icons.touch_app_rounded,
              onTap: selecting ? null : onChoose,
            ),
          ],
        ],
      ),
    );
  }
}

class _EarlyPaymentBenefitOptionSummary extends StatelessWidget {
  final EarlyPaymentBenefitOption option;

  const _EarlyPaymentBenefitOptionSummary({required this.option});

  @override
  Widget build(BuildContext context) {
    final enabled = option.available;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: enabled
            ? context.brandPrimary.withValues(alpha: 0.055)
            : const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            _earlyPaymentBenefitIcon(option.type),
            size: 19,
            color: enabled ? context.brandPrimary : context.appSecondaryInk,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _earlyPaymentBenefitTitle(context, option.type),
                  style: TextStyle(
                    color: enabled ? context.appInk : context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  enabled
                      ? _earlyPaymentBenefitValue(context, option)
                      : _earlyPaymentUnavailableText(
                          context,
                          option.unavailableReason,
                        ),
                  style: TextStyle(
                    color: context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EarlyPaymentBenefitChoiceTile extends StatelessWidget {
  final EarlyPaymentBenefitOption option;
  final bool selected;
  final VoidCallback? onTap;

  const _EarlyPaymentBenefitChoiceTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: selected
                ? context.brandPrimary.withValues(alpha: 0.09)
                : option.available
                ? context.appInset(const Color(0xFFF8FAFC))
                : const Color(0xFFF1F3F5),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? context.brandPrimary.withValues(alpha: 0.42)
                  : Colors.black.withValues(alpha: 0.04),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.brandPrimary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _earlyPaymentBenefitIcon(option.type),
                  color: option.available
                      ? context.brandPrimary
                      : context.appSecondaryInk,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _earlyPaymentBenefitTitle(context, option.type),
                      style: TextStyle(
                        color: context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.available
                          ? _earlyPaymentBenefitValue(context, option)
                          : _earlyPaymentUnavailableText(
                              context,
                              option.unavailableReason,
                            ),
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: option.available
                    ? context.brandPrimary
                    : context.appSecondaryInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _earlyPaymentBenefitStateText(
  BuildContext context,
  EarlyPaymentBenefit benefit,
) {
  final selected = benefit.selectedType;
  if (selected == null &&
      !benefit.isSelectionWindowOpen &&
      (benefit.state == EarlyPaymentBenefitState.available ||
          benefit.state == EarlyPaymentBenefitState.selectionRequired)) {
    return tr(context, ru: 'Срок выбора бонуса истёк.', zh: '优惠选择期限已过。');
  }
  return switch (benefit.state) {
    EarlyPaymentBenefitState.available => tr(
      context,
      ru: 'Выберите один бонус до начала оплаты. После выбора изменить его нельзя.',
      zh: '付款前请选择一项优惠，确认后不可更改。',
    ),
    EarlyPaymentBenefitState.selectionRequired =>
      benefit.hasTimelyEvidence
          ? tr(
              context,
              ru: 'Чек загружен вовремя. Выберите бонус — после этого мы продолжим проверку оплаты.',
              zh: '付款凭证已按时上传。请选择优惠，以便继续审核付款。',
            )
          : tr(
              context,
              ru: 'Оплата ожидает распределения. Сначала выберите бонус.',
              zh: '付款正在等待匹配，请先选择优惠。',
            ),
    EarlyPaymentBenefitState.selected => tr(
      context,
      ru: 'Выбран бонус «${selected == null ? '—' : _earlyPaymentBenefitTitle(context, selected)}». Он зафиксирован в счёте.',
      en: 'The bonus "${selected == null ? '—' : _earlyPaymentBenefitTitle(context, selected)}" has been selected.',
      be: 'Выбраны бонус «${selected == null ? '—' : _earlyPaymentBenefitTitle(context, selected)}». Ён зафіксаваны ў рахунку.',
      zh: '已选择“${selected == null ? '—' : _earlyPaymentBenefitTitle(context, selected)}”，并已记录到账单。',
    ),
    EarlyPaymentBenefitState.applied => tr(
      context,
      ru: 'Бонус применён и зафиксирован в оплаченной накладной.',
      zh: '优惠已生效并记录在已付款账单中。',
    ),
    EarlyPaymentBenefitState.expired => tr(
      context,
      ru: 'Срок выбора бонуса истёк.',
      zh: '优惠选择期限已过。',
    ),
    EarlyPaymentBenefitState.cancelled => tr(
      context,
      ru: 'Предложение бонуса отменено.',
      zh: '优惠已取消。',
    ),
    EarlyPaymentBenefitState.reversed => tr(
      context,
      ru: 'Бонус отменён после возврата оплаты. История сохранена.',
      zh: '付款撤销后优惠已撤销，历史记录已保留。',
    ),
    EarlyPaymentBenefitState.unknown => tr(
      context,
      ru: 'Статус бонуса обновляется.',
      zh: '优惠状态正在更新。',
    ),
  };
}

String _earlyPaymentUnavailableText(BuildContext context, String? reason) {
  return switch (reason) {
    'insurance_value_missing' => tr(
      context,
      ru: 'В счёте не указана страховая стоимость',
      zh: '账单中未填写保险价值',
    ),
    'insurance_limit_exceeded' => tr(
      context,
      ru: 'Страховая стоимость выше лимита предложения',
      zh: '保险价值超过优惠限额',
    ),
    _ => tr(context, ru: 'Недоступно для этого счёта', zh: '此账单不可用'),
  };
}

class _InvoicePaymentReviewBanner extends StatelessWidget {
  const _InvoicePaymentReviewBanner();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (_, ink, fill) = cargoInvoiceStatus(context, 'payment_review');
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 9,
        children: [
          Icon(Icons.schedule_rounded, size: 19, color: ink),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  tr(context, ru: 'Проверяем оплату', zh: '正在审核付款'),
                  style: design.text(
                    15,
                    FontWeight.w800,
                    color: ink,
                    lineHeight: 20,
                  ),
                ),
                Text(
                  tr(
                    context,
                    ru: 'Статус обновится после подтверждения платежа.',
                    zh: '付款确认后将更新状态。',
                  ),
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
    );
  }
}

class _InvoiceBankQrRateBanner extends StatelessWidget {
  const _InvoiceBankQrRateBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.brandPrimary.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: context.brandPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.currency_exchange_rounded,
              color: context.brandInk,
              size: 18,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Оплата в рублях временно недоступна',
                    zh: '卢布支付暂不可用',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 14.5,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    context,
                    ru: 'Оплатить счёт в рублях можно будет после обновления курса валют на текущий день. Пока можно выбрать оплату через менеджера.',
                    zh: '当天汇率更新后即可使用卢布支付。目前可选择通过经理付款。',
                  ),
                  style: TextStyle(
                    color: context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 12.8,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Детальный лист счёта ─────────────────────────────────────────────────────

class _InvoiceDetailSheet extends ConsumerStatefulWidget {
  final InvoiceItem item;
  final String clientCode;
  final double bonusBalance;
  final double maxBonusPercent;
  final ValueChanged<InvoiceItem> onPay;
  final VoidCallback onBonusApplied;

  final bool postDelivery;

  const _InvoiceDetailSheet({
    this.postDelivery = false,
    required this.item,
    required this.clientCode,
    required this.bonusBalance,
    required this.maxBonusPercent,
    required this.onPay,
    required this.onBonusApplied,
  });

  @override
  ConsumerState<_InvoiceDetailSheet> createState() =>
      _InvoiceDetailSheetState();
}

class _PendingInvoiceBonus {
  _PendingInvoiceBonus(this.amount, this.previouslyApplied);
  final double amount;
  final double previouslyApplied;
  double? discount;
  bool accepted = false;
}

// Only ask for a gift during the payment pause in the local Chrome run.
// The API still checks the signed-in account and the specific invoice.
final _pausedGiftProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  id,
) async {
  if (ref.watch(activeClientCodeProvider) != '2A-01') return false;
  final owner = ref.watch(
    authProvider.select(
      (state) => state.isLoggedIn ? (state.clientId, state.userDomain) : null,
    ),
  );
  if (owner?.$1 == null) return false;
  final service = ref.watch(invoicePaymentOptionsServiceProvider);
  final runtime = await AppRuntimeInfo.instance.snapshot();
  if (!ref.mounted || !runtime.isLocalChromeRun) return false;
  return (await service.fetch(id)).actionableGift != null;
});

final _pendingInvoiceBonusesProvider =
    Provider<Map<String, _PendingInvoiceBonus>>((ref) {
      ref.watch(
        authProvider.select((state) => (state.clientId, state.userDomain)),
      );
      return {};
    });

class _InvoiceDetailSheetState extends ConsumerState<_InvoiceDetailSheet> {
  final _expandedBoxIds = <int>{};
  final _sheetKey = GlobalKey();
  final _detailsScroll = ScrollController(keepScrollOffset: false);
  final _bonusKgCtrl = TextEditingController();
  final Map<EarlyPaymentBenefitType, String> _selectionKeys = {};
  bool _isApplyingBonus = false;
  bool _openingPayment = false;
  bool _showingUnknownBonus = false;
  double? _confirmedBonusDiscount;
  double? _confirmedBonusBalance;
  bool _isSelectingEarlyPaymentBenefit = false;
  EarlyPaymentBenefit? _selectedBenefitOverride;
  Timer? _earlyPaymentExpiryTimer;
  NavigatorState? _benefitChoiceNavigator;
  DateTime? _scheduledBenefitExpiry;

  @override
  void initState() {
    super.initState();
    _scheduleBenefitExpiry(widget.item.earlyPaymentBenefit);
  }

  @override
  void dispose() {
    _earlyPaymentExpiryTimer?.cancel();
    _bonusKgCtrl.dispose();
    _detailsScroll.dispose();
    super.dispose();
  }

  void _scheduleBenefitExpiry(EarlyPaymentBenefit? benefit) {
    final expiry = benefit?.expiresAt;
    if (benefit == null ||
        benefit.selectedType != null ||
        !benefit.isSelectionWindowOpen) {
      _earlyPaymentExpiryTimer?.cancel();
      _scheduledBenefitExpiry = expiry;
      return;
    }
    if (_scheduledBenefitExpiry == expiry &&
        _earlyPaymentExpiryTimer?.isActive == true) {
      return;
    }
    _earlyPaymentExpiryTimer?.cancel();
    _scheduledBenefitExpiry = expiry;
    _earlyPaymentExpiryTimer = Timer(
      benefit.timeUntilSelectionCloses + const Duration(milliseconds: 25),
      () {
        if (!mounted) return;
        final navigator = _benefitChoiceNavigator;
        _benefitChoiceNavigator = null;
        if (navigator?.canPop() == true) navigator!.pop(false);
        setState(() {});
        _invalidateInvoiceData();
      },
    );
  }

  InvoiceItem get _currentItem =>
      ref.read(invoiceByIdProvider(widget.item.id)).asData?.value ??
      widget.item;

  EarlyPaymentBenefit? _benefitFor(InvoiceItem item) {
    final current = item.earlyPaymentBenefit;
    if (current?.selectedType != null || _selectedBenefitOverride == null) {
      return current;
    }
    return _selectedBenefitOverride;
  }

  void _invalidateInvoiceData() {
    ref.invalidate(_pausedGiftProvider(widget.item.id));
    final activeCode = ref.read(activeClientCodeProvider);
    if (activeCode != null) {
      ref.invalidate(invoicesListProvider(activeCode));
      ref.invalidate(invoiceDirectoryPageProvider);
      ref.invalidate(invoiceDirectoryProvider);
      ref.invalidate(invoicesDigestProvider(activeCode));
      ref.invalidate(invoicesCountProvider(activeCode));
    }
    ref.invalidate(invoiceByIdProvider(widget.item.id));
  }

  Future<bool> _selectBenefit(EarlyPaymentBenefitType type) async {
    if (_isSelectingEarlyPaymentBenefit) return false;
    final currentBenefit = _benefitFor(_currentItem);
    if (currentBenefit == null || !currentBenefit.canSelect) {
      AppToast.show(
        context,
        tr(context, ru: 'Срок выбора бонуса истёк', zh: '优惠选择期限已结束'),
        isError: true,
      );
      return false;
    }
    setState(() => _isSelectingEarlyPaymentBenefit = true);
    try {
      final benefit = await selectEarlyPaymentBenefit(
        ref.read(apiClientProvider),
        invoiceId: widget.item.id,
        benefitType: type,
        idempotencyKey: _selectionKeys.putIfAbsent(
          type,
          () => _earlyPaymentIdempotencyKey(widget.item.id, type),
        ),
      );
      if (!mounted) return false;
      setState(() => _selectedBenefitOverride = benefit);
      _scheduleBenefitExpiry(benefit);
      _invalidateInvoiceData();
      AppToast.show(
        context,
        tr(context, ru: 'Бонус выбран и сохранён в счёте', zh: '优惠已选择并保存到账单'),
      );
      return !benefit.requiresSelectionBeforePayment;
    } on DioException catch (error) {
      if (!mounted) return false;
      final responseData = error.response?.data;
      final message = responseData is Map
          ? responseData['error']?.toString()
          : null;
      AppToast.show(
        context,
        message?.isNotEmpty == true
            ? message!
            : tr(
                context,
                ru: 'Не удалось сохранить бонус. Попробуйте ещё раз.',
                zh: '无法保存优惠，请重试。',
              ),
        isError: true,
      );
      return false;
    } on FormatException {
      if (!mounted) return false;
      AppToast.show(
        context,
        tr(
          context,
          ru: 'Сервер вернул неполные данные. Обновите счёт и повторите.',
          zh: '服务器返回的数据不完整，请刷新账单后重试。',
        ),
        isError: true,
      );
      return false;
    } finally {
      if (mounted) setState(() => _isSelectingEarlyPaymentBenefit = false);
    }
  }

  Future<bool> _ensureEarlyPaymentBenefitSelected(InvoiceItem item) async {
    final benefit = _benefitFor(item);
    if (benefit?.requiresSelectionBeforePayment != true) return true;
    if (benefit == null || !benefit.canSelect) {
      AppToast.show(
        context,
        tr(
          context,
          ru: 'Сначала обновите счёт, чтобы выбрать бонус перед оплатой.',
          zh: '请先刷新账单，然后在付款前选择优惠。',
        ),
        isError: true,
      );
      return false;
    }
    await _showEarlyPaymentBenefitChoice(benefit);
    // Choosing a benefit is a separate, visible step. Keep the invoice open
    // so the client can review the saved choice before starting payment.
    return false;
  }

  Future<bool?> _showEarlyPaymentBenefitChoice(EarlyPaymentBenefit benefit) {
    if (!benefit.canSelect) return Future<bool?>.value(false);
    EarlyPaymentBenefitType? selectedType;
    _scheduleBenefitExpiry(benefit);
    final result = showBlurredModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: cargoPaymentScrim,
      backdropBlurSigma: 6,
      mobileBorderRadius: cargoPaymentRadius,
      builder: (sheetContext) {
        _benefitChoiceNavigator = Navigator.of(sheetContext);
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) => CargoPaymentSheet(
            title: tr(
              sheetContext,
              ru: 'Один бонус за быструю оплату',
              zh: '选择一项提前付款优惠',
            ),
            footer: _InvoicePrimaryButton(
              label: _isSelectingEarlyPaymentBenefit
                  ? tr(sheetContext, ru: 'Сохраняем…', zh: '正在保存…')
                  : tr(sheetContext, ru: 'Выбрать бонус', zh: '确认选择'),
              icon: Icons.check_rounded,
              onTap: selectedType == null || _isSelectingEarlyPaymentBenefit
                  ? null
                  : () async {
                      final saved = await _selectBenefit(selectedType!);
                      if (!sheetContext.mounted) return;
                      if (saved) Navigator.of(sheetContext).pop(true);
                    },
            ),
            child: Column(
              children: benefit.options
                  .where((option) => option.enabled)
                  .map(
                    (option) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _EarlyPaymentBenefitChoiceTile(
                        option: option,
                        selected: selectedType == option.type,
                        onTap: option.available
                            ? () => setSheetState(() {
                                selectedType = option.type;
                              })
                            : null,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        );
      },
    );
    return result.whenComplete(() => _benefitChoiceNavigator = null);
  }

  Future<void> _openInvoicePayment({bool paymentPaused = false}) async {
    if (_openingPayment ||
        _isApplyingBonus ||
        ref.read(_pendingInvoiceBonusesProvider).containsKey(widget.item.id)) {
      return;
    }
    final details = ref.read(invoiceByIdProvider(widget.item.id));
    final invoice = details.asData?.value;
    if (details.isLoading ||
        invoice == null ||
        !canOpenInvoicePayment(invoice)) {
      return;
    }
    _openingPayment = true;
    try {
      await _openPaymentFlow(paymentPaused: paymentPaused);
    } finally {
      _openingPayment = false;
    }
  }

  Future<void> _openPaymentFlow({required bool paymentPaused}) async {
    final item = _currentItem;
    final paymentOwner = ref.read(authProvider);
    final ownerKey = (
      paymentOwner.isLoggedIn,
      paymentOwner.clientId,
      paymentOwner.userDomain,
    );
    final clientCode = ref.read(activeClientCodeProvider);
    bool sameOwner() {
      final current = ref.read(authProvider);
      return ownerKey ==
              (current.isLoggedIn, current.clientId, current.userDomain) &&
          clientCode != null &&
          ref.read(activeClientCodeProvider) == clientCode;
    }

    if (!paymentOwner.isLoggedIn || !sameOwner()) return;
    final service = ref.read(invoicePaymentOptionsServiceProvider);
    InvoicePaymentOptions options;
    try {
      options = await service.fetch(item.id);
      if (!mounted || !sameOwner()) return;
      final gift = options.actionableGift;
      if (gift != null) {
        final proceed = await showBlurredModalBottomSheet<bool>(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          barrierColor: const Color(0x541d1525),
          mobileBorderRadius: InvoiceGiftSheet.radius,
          mobileTopClearance: 14,
          builder: (_) => InvoiceGiftSheet(
            paymentPaused: paymentPaused,
            invoiceNumber: item.invoiceNumber,
            initialGift: gift,
            initialTotalUsd: options.totalUsd ?? item.totalCostUsd,
            updateGift: (action, {amountCny}) =>
                service.updateGift(item.id, action, amountCny: amountCny),
            reload: () => service.fetch(item.id),
          ),
        );
        if (!mounted || !sameOwner()) return;
        _invalidateInvoiceData();
        if (paymentPaused || proceed != true) return;
        options = await service.fetch(item.id);
      } else if (paymentPaused) {
        _invalidateInvoiceData();
        AppToast.show(
          context,
          tr(
            context,
            ru: 'Подарок больше недоступен для этого счёта.',
            zh: '此账单已无法领取礼物。',
          ),
        );
        return;
      }
      if (!mounted || !sameOwner()) return;
      if (options.paymentGift?.hasDrawn != true) {
        final needsChoice =
            _benefitFor(item)?.requiresSelectionBeforePayment == true;
        if (!await _ensureEarlyPaymentBenefitSelected(item)) return;
        if (!mounted || !sameOwner()) return;
        if (needsChoice) options = await service.fetch(item.id);
      }
    } catch (_) {
      if (!mounted || !sameOwner()) return;
      AppToast.show(
        context,
        tr(
          context,
          ru: 'Не удалось загрузить текущую оплату. Повторите.',
          zh: '无法加载现有付款，请重试',
        ),
        isError: true,
      );
      return;
    }
    if (!mounted || !sameOwner()) return;
    final existing = options.activePayment;
    final activeMethod = options.activeMethod;
    final draft = ref
        .read(invoicePaymentMethodDraftsProvider)
        .selected(item.id);
    final draftChangesMethod =
        draft != null &&
        draft != activeMethod &&
        options.methods.any(
          (method) => method.code == draft && method.available,
        );
    final selectedMethodAvailable = options.methods.any(
      (method) => method.code == activeMethod && method.available,
    );
    final canResumeSelected =
        options.canChange &&
        options.lockedReason == null &&
        selectedMethodAvailable &&
        !draftChangesMethod &&
        isInvoiceQrMethod(activeMethod);
    InvoicePaymentSelection? resume = options.resumablePayment(
      draftMethod: draft,
    );
    var needsBankStart = false;
    if (canResumeSelected) {
      if (resume == null &&
          !options.hasResumeDecision &&
          activeMethod == 'bank_qr' &&
          existing == null) {
        // Older GET responses omit bank snapshots. The user's Pay action may
        // reopen through the existing authenticated, idempotent start endpoint,
        // which revalidates ownership, current quote and receipt locks itself.
        resume = const InvoicePaymentSelection(
          method: 'bank_qr',
          canChange: true,
        );
        needsBankStart = true;
      }
    }
    if ((resume == null || needsBankStart) &&
        !await _ensurePaymentOperatorsWorking()) {
      return;
    }
    if (!mounted || !sameOwner()) return;
    final invoiceNavigator = Navigator.of(context);
    while (mounted) {
      InvoicePaymentMethodSheet methodSheet(BuildContext context) =>
          InvoicePaymentMethodSheet(
            invoiceId: item.id,
            invoiceNumber: item.invoiceNumber,
            postDelivery: widget.postDelivery,
            amountUsd: cargoInvoiceUsdAmount(
              options.totalUsd ?? item.totalCostUsd,
            ),
          );
      final selection =
          resume ??
          await (widget.postDelivery
              ? invoiceNavigator.push<InvoicePaymentSelection>(
                  MaterialPageRoute(builder: methodSheet),
                )
              : showBlurredModalBottomSheet<InvoicePaymentSelection>(
                  context: context,
                  useRootNavigator: true,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: Colors.transparent,
                  barrierColor: cargoPaymentScrim,
                  backdropBlurSigma: 6,
                  mobileBorderRadius: cargoPaymentRadius,
                  builder: methodSheet,
                ));
      resume = null;
      if (!mounted || !sameOwner() || selection == null) return;
      _invalidateInvoiceData();
      if (selection.method == 'manager') {
        final updated = options.paymentGift?.hasDrawn == true
            ? await ref.read(invoiceByIdProvider(item.id).future)
            : null;
        if (!mounted || !sameOwner()) return;
        widget.onPay(updated ?? _currentItem);
        return;
      }
      var changeRequested = false;
      BankQrPaymentSheet paymentSheet(BuildContext paymentContext) =>
          BankQrPaymentSheet(
            invoiceId: item.id,
            invoiceNumber: item.invoiceNumber,
            selection: selection,
            postDelivery: widget.postDelivery,
            onChangeMethod: selection.canChange
                ? () {
                    changeRequested = true;
                    Navigator.of(paymentContext).pop(false);
                  }
                : null,
          );
      final changed = await (widget.postDelivery
          ? invoiceNavigator.push<bool>(
              MaterialPageRoute(builder: paymentSheet),
            )
          : showBlurredModalBottomSheet<bool>(
              context: context,
              useRootNavigator: true,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: Colors.transparent,
              barrierColor: cargoPaymentScrim,
              backdropBlurSigma: 6,
              mobileBorderRadius: cargoPaymentRadius,
              builder: paymentSheet,
            ));
      if (!mounted || !sameOwner()) return;
      _invalidateInvoiceData();
      if (changed == true) {
        widget.onBonusApplied();
        invoiceNavigator.pop();
        return;
      }
      if (!changeRequested || !sameOwner()) return;
      if (!await _ensurePaymentOperatorsWorking()) return;
      if (!mounted || !sameOwner()) return;
    }
  }

  Future<bool> _ensurePaymentOperatorsWorking() async {
    final current = ref.read(paymentOperatorStatusProvider).asData?.value;
    final status =
        current ??
        await ref.read(paymentOperatorStatusProvider.future) ??
        PaymentOperatorStatus.workingFallback;
    if (status.working) return true;
    if (mounted) {
      AppToast.show(
        context,
        tr(
          context,
          ru: 'Операторы оплаты сейчас отдыхают. Все способы оплаты временно недоступны.',
          zh: '支付客服当前休息中，所有支付方式暂时不可用。',
        ),
        isError: true,
      );
    }
    return false;
  }

  void _openInvoicePhotos(
    InvoiceItem item,
    List<String> urls,
    int index,
    String title,
  ) {
    final photos = [
      for (final url in urls)
        PhotoItem(
          url: ApiConfig.getMediaUrl(url),
          date: item.updatedAt ?? item.createdAt ?? DateTime.now(),
        ),
    ];
    if (index < 0 || index >= photos.length) return;

    PhotoViewerScreen.openFullscreen(
      context,
      item: photos[index],
      gallery: photos,
      initialIndex: index,
      title: title,
    );
  }

  void _showInvoiceStatusTimeline(List<InvoiceStatus> statuses) {
    final item = _currentItem;
    final history = [...item.statusHistory]
      ..sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );
    if (history.isEmpty) {
      history.add(
        StatusTimelineEntry(
          statusCode: item.status,
          createdAt: item.updatedAt ?? item.createdAt,
        ),
      );
    }
    final design = CargoDesign(context);
    showBlurredModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: cargoPaymentScrim,
      mobileBorderRadius: cargoPaymentRadius,
      backdropBlurSigma: 6,
      builder: (sheetContext) => CargoPaymentSheet(
        title: tr(context, ru: 'История статусов', zh: '状态记录'),
        subtitle: item.invoiceNumber,
        footer: _InvoiceSecondaryButton(
          label: tr(context, ru: 'К счёту', zh: '返回账单'),
          onTap: () => Navigator.of(sheetContext).pop(),
        ),
        child: Container(
          decoration: design.box(color: cargoInvoiceInset(context), radius: 14),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
          child: Column(
            children: [
              for (var i = 0; i < history.length; i++) ...[
                if (i > 0) Divider(height: 1, color: design.border),
                _buildHistoryRow(history[i], statuses),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryRow(
    StatusTimelineEntry event,
    List<InvoiceStatus> statuses,
  ) {
    final design = CargoDesign(context);
    final configuredName = statuses
        .where((status) => status.code == event.statusCode)
        .firstOrNull
        ?.nameRu;
    final (title, color, _) = cargoInvoiceStatus(
      context,
      event.statusCode,
      fallback: configuredName,
    );
    final date = event.createdAt?.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        spacing: 8,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 8),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: design.text(
                    15,
                    FontWeight.w800,
                    color: color,
                    lineHeight: 19,
                  ),
                ),
                if (event.description case final description?
                    when description.trim().isNotEmpty)
                  Text(
                    description,
                    style: design.text(
                      12,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 17,
                    ),
                  ),
              ],
            ),
          ),
          if (date != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                DateFormat(
                  tr(context, ru: 'dd MMM · HH:mm', zh: 'M月d日 · HH:mm'),
                  AppCopy.languageOf(context),
                ).format(date),
                textAlign: TextAlign.right,
                style: design.text(
                  12,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 17,
                ),
              ),
            ),
        ],
      ),
    );
  }

  double get _enteredBonus =>
      double.tryParse(_bonusKgCtrl.text.trim().replaceAll(',', '.')) ?? 0;

  double _bonusLimit(InvoiceItem item, double balance, double percent) {
    final remaining = item.weight * (percent / 100) - item.bonusKgApplied;
    final available = max(0.0, min(balance, remaining));
    return ((available * 100) + 1e-8).floor() / 100;
  }

  void _showBonusToast(String title, {String? message, bool isError = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final frame = _sheetKey.currentContext?.findRenderObject();
      final top = frame is RenderBox
          ? frame.localToGlobal(Offset.zero).dy
          : 0.0;
      final height = MediaQuery.sizeOf(context).height;
      final inset = top >= MediaQuery.viewPaddingOf(context).top + 86
          ? height - top + 13
          : null;
      AppToast.showCargo(
        context,
        title,
        message: message,
        isError: isError,
        bottomInset: inset,
      );
    });
  }

  void _showBonusError([DioException? error]) {
    final status = error?.response?.statusCode;
    _showBonusToast(
      tr(context, ru: 'Не удалось применить бонусы', zh: '无法抵扣奖励'),
      message: status == 401 || status == 403
          ? ErrorUtils.getErrorInfo(error).getMessage(context)
          : tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
      isError: true,
    );
  }

  Future<void> _applyBonusKg() async {
    if (_isApplyingBonus) return;
    final pending = ref.read(_pendingInvoiceBonusesProvider);
    final item = _currentItem;
    final kg = _enteredBonus;
    final current = ref.read(referralProvider).asData?.value;
    final balance = current?.referralKgBalance ?? widget.bonusBalance;
    final percent = current?.maxBonusPercent ?? widget.maxBonusPercent;
    if (pending.containsKey(item.id) ||
        item.status.toLowerCase() != 'unpaid' ||
        item.bonusKgApplied > 0 ||
        !kg.isFinite ||
        kg <= 0 ||
        kg > _bonusLimit(item, balance, percent)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (_detailsScroll.hasClients) _detailsScroll.jumpTo(0);
    final operation = _PendingInvoiceBonus(kg, item.bonusKgApplied);
    pending[item.id] = operation;
    setState(() {
      _isApplyingBonus = true;
      _showingUnknownBonus = false;
    });

    try {
      final response = await ref
          .read(apiClientProvider)
          .postOnce<Map<String, dynamic>>(
            '/client/invoices/${item.id}/apply-bonus',
            data: {'bonusKg': kg},
          );
      operation.accepted = true;
      final data = response.data?['data'];
      if (data is Map && data['discountUsd'] is num) {
        operation.discount = (data['discountUsd'] as num).toDouble();
      }
      if (mounted) await _checkBonusStatus(operation);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final definitiveFailure =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          (status != null && status >= 400 && status < 500 && status != 408);
      if (!operation.accepted && definitiveFailure) {
        pending.remove(item.id);
        if (mounted) _showBonusError(error);
      } else if (!operation.accepted &&
          status != null &&
          status >= 500 &&
          mounted) {
        try {
          await _checkBonusStatus(operation);
        } catch (_) {
          // The outcome remains unknown if the read fails.
        }
      }
    } catch (_) {
      // Keep the operation available for verification after a lost response.
    } finally {
      if (mounted) setState(() => _isApplyingBonus = false);
    }
  }

  Future<void> _checkBonusStatus(_PendingInvoiceBonus operation) async {
    final id = widget.item.id;
    final pending = ref.read(_pendingInvoiceBonusesProvider);
    final invoice = await ref.refresh(invoiceByIdProvider(id).future);
    if (!mounted ||
        invoice == null ||
        invoice.id != id ||
        pending[id] != operation) {
      return;
    }

    if (invoice.bonusKgApplied <= operation.previouslyApplied) {
      if (operation.accepted) return;
      pending.remove(id);
      _showBonusError();
      return;
    }
    final applied = invoice.bonusKgApplied - operation.previouslyApplied;
    final previousBalance =
        ref.read(referralProvider).asData?.value.referralKgBalance ??
        widget.bonusBalance;
    final discount = operation.discount;
    _confirmedBonusDiscount = discount;
    _confirmedBonusBalance = max(0.0, previousBalance - applied);
    pending.remove(id);
    if (_detailsScroll.hasClients) _detailsScroll.jumpTo(0);
    _bonusKgCtrl.clear();
    widget.onBonusApplied();
    _showBonusToast(
      tr(
        context,
        ru: 'Списано ${invoiceBonusNumber(context, applied)} бонусных кг',
        en: '${invoiceBonusNumber(context, applied)} bonus kg written off',
        be: 'Спісана ${invoiceBonusNumber(context, applied)} бонусных кг',
        zh: '已抵扣 ${invoiceBonusKg(context, applied)}奖励',
      ),
    );
  }

  Future<void> _verifyBonus(_PendingInvoiceBonus operation) async {
    if (_isApplyingBonus) return;
    setState(() {
      _isApplyingBonus = true;
      _showingUnknownBonus = true;
    });
    try {
      await _checkBonusStatus(operation);
    } catch (_) {
      // Keep the check action available after a failed read.
    } finally {
      if (mounted) setState(() => _isApplyingBonus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(_pendingInvoiceBonusesProvider)[widget.item.id];
    if (pending != null && (!_isApplyingBonus || _showingUnknownBonus)) {
      return _buildUnknownBonus(pending);
    }
    final details = ref.watch(invoiceByIdProvider(widget.item.id));
    final complete = details.asData?.value;
    if (complete == null &&
        (widget.item.detailRequired || canOpenInvoicePayment(widget.item))) {
      return CargoPaymentSheet(
        title: tr(
          context,
          ru: 'Счёт ${widget.item.invoiceNumber}',
          en: 'Invoice ${widget.item.invoiceNumber}',
          be: 'Рахунак ${widget.item.invoiceNumber}',
          zh: '账单 ${widget.item.invoiceNumber}',
        ),
        child: details.isLoading
            ? AppSkeleton(kind: SkeletonKind.detail, post: widget.postDelivery)
            : Column(
                children: [
                  Text(
                    tr(
                      context,
                      ru: 'Не удалось загрузить детали счёта.',
                      zh: '账单详情加载失败。',
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(invoiceByIdProvider(widget.item.id)),
                    child: Text(tr(context, ru: 'Повторить', zh: '重试')),
                  ),
                ],
              ),
      );
    }
    final item = complete ?? widget.item;
    final canOpenPayment = canOpenInvoicePayment(item);
    final operatorsSleeping =
        canOpenPayment &&
        paymentOperatorStatusOrWorking(
          ref.watch(paymentOperatorStatusProvider),
        ).sleeping;
    final df = cargoInvoiceDateFormat(context);
    final status = cargoInvoiceStatus(
      context,
      item.status,
      fallback: item.statusName,
      fallbackColor: parseCargoInvoiceStatusColor(item.statusColor),
    );
    final invoiceStatuses =
        ref.watch(invoiceStatusesProvider).asData?.value ??
        const <InvoiceStatus>[];
    final rateUnit = item.clientRatePerCubicMeter
        ? cargoInvoiceCubicMeter(context)
        : cargoInvoiceKg(context);
    final pricePerKg = item.bonusPricePerKg;
    final canApplyBonus =
        item.status.toLowerCase() == 'unpaid' && pricePerKg > 0;
    final needsBonusBalance =
        !item.isPost && (item.bonusKgApplied > 0 || canApplyBonus);
    final referral = needsBonusBalance
        ? ref.watch(referralProvider).asData?.value
        : null;
    final balance =
        referral?.referralKgBalance ??
        _confirmedBonusBalance ??
        widget.bonusBalance;
    final maxKg = _bonusLimit(
      item,
      balance,
      referral?.maxBonusPercent ?? widget.maxBonusPercent,
    );
    final enteredKg = _enteredBonus;
    final bonusDiscount = pricePerKg > 0
        ? ((item.bonusKgApplied > 0 ? item.bonusKgApplied : enteredKg) *
                      pricePerKg *
                      100)
                  .round() /
              100
        : null;
    final isPaymentReview = item.status.toLowerCase() == 'payment_review';
    final paymentSummary = item.paymentSummary;
    final isUnpaid = _isInvoiceUnpaid(item);
    final pausedGift =
        kDebugMode &&
        kIsWeb &&
        operatorsSleeping &&
        canOpenPayment &&
        !item.isPost &&
        widget.clientCode == ref.watch(activeClientCodeProvider) &&
        ref.watch(_pausedGiftProvider(item.id)).asData?.value == true;
    final paymentLabel = paymentSummary?.isPartial == true
        ? tr(context, ru: 'Доплатить', zh: '补付款项')
        : item.paymentGift?.hasResult == true
        ? tr(context, ru: 'Продолжить оплату', zh: '继续付款')
        : tr(context, ru: 'Оплатить', zh: '付款');
    final packagingBreakdown = item.packagingBreakdown;
    final earlyPaymentBenefit = _benefitFor(item);
    _scheduleBenefitExpiry(earlyPaymentBenefit);
    final showBonusSection =
        needsBonusBalance && (item.bonusKgApplied > 0 || balance > 0);
    final compactBonus = showBonusSection && canOpenPayment;
    final showBankQrRateBanner =
        isUnpaid &&
        !item.bankQrPaymentAvailable &&
        (item.bankQrPaymentUnavailableReason == 'rate_stale' ||
            item.bankQrPaymentUnavailableReason == 'no_rate' ||
            item.bankQrPaymentUnavailableReason == 'rate_invalid');

    return PopScope(
      canPop: !_isApplyingBonus,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: CargoPaymentSheet(
          key: _sheetKey,
          compact: compactBonus,
          bodyController: _detailsScroll,
          title: tr(
            context,
            ru: 'Счёт ${item.invoiceNumber}',
            en: 'Invoice ${item.invoiceNumber}',
            be: 'Рахунак ${item.invoiceNumber}',
            zh: '账单 ${item.invoiceNumber}',
          ),
          trailing: compactBonus
              ? null
              : CargoInvoiceStatus(status, filled: true),
          handle: widget.postDelivery
              ? const SizedBox(height: 12)
              : Center(
                  child: SizedBox(
                    width: 42,
                    child: TrainingTarget(
                      id: 'invoice.sheet.dismiss',
                      onActivate: _isApplyingBonus
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: CargoSheetHandle(bottom: compactBonus ? 14 : 10),
                    ),
                  ),
                ),
          keyboardAware: true,
          summary: compactBonus
              ? TrainingTarget(
                  id: 'invoice.amount',
                  child: InvoiceBonusPayable(
                    amount: cargoInvoiceUsdAmount(item.totalCostUsd),
                  ),
                )
              : _InvoiceDetailSummaryCard(item: item, payable: canOpenPayment),
          footer: canOpenPayment
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (operatorsSleeping) ...[
                      const TrainingTarget(
                        id: 'invoice.pay.unavailable',
                        child: PaymentOperatorSleepingNotice(compact: true),
                      ),
                      const SizedBox(height: 8),
                      if (pausedGift)
                        _InvoicePrimaryButton(
                          label: tr(
                            context,
                            ru: 'Подарки за оплату',
                            zh: '付款礼物',
                          ),
                          icon: Icons.card_giftcard_outlined,
                          onTap: _isApplyingBonus
                              ? null
                              : () => _openInvoicePayment(paymentPaused: true),
                        )
                      else
                        _InvoiceSecondaryButton(
                          label: tr(context, ru: 'Закрыть', zh: '关闭'),
                          onTap: () => Navigator.of(context).pop(),
                        ),
                    ] else ...[
                      TrainingTarget(
                        id: 'invoice.pay',
                        child: SizedBox(
                          width: double.infinity,
                          child: showBonusSection
                              ? ReferralAction(
                                  label: paymentLabel,
                                  icon: 'invoiceWallet',
                                  primary:
                                      item.bonusKgApplied > 0 ||
                                      enteredKg <= 0 ||
                                      enteredKg > maxKg ||
                                      _isApplyingBonus,
                                  onPressed: _isApplyingBonus
                                      ? null
                                      : _openInvoicePayment,
                                )
                              : _InvoicePrimaryButton(
                                  label: paymentLabel,
                                  cargoIcon: 'invoiceWallet',
                                  onTap: _openInvoicePayment,
                                ),
                        ),
                      ),
                    ],
                  ],
                )
              : _InvoiceSecondaryButton(
                  label: tr(context, ru: 'Закрыть', zh: '关闭'),
                  onTap: () => Navigator.of(context).pop(),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (item.paymentGift case final gift?
                  when gift.hasResult || gift.applied) ...[
                InvoiceGiftNotice(gift: gift),
                const SizedBox(height: 12),
              ],
              if (showBonusSection) ...[
                InvoiceBonusPanel(
                  controller: _bonusKgCtrl,
                  balance: balance,
                  limit: maxKg,
                  entered: enteredKg,
                  applied: item.bonusKgApplied,
                  discount: _confirmedBonusDiscount ?? bonusDiscount,
                  busy: _isApplyingBonus,
                  onChanged: () => setState(() {}),
                  onApply: _applyBonusKg,
                ),
                const SizedBox(height: 12),
              ],
              if (compactBonus) ...[
                CargoInvoiceStatus(status, filled: true),
                const SizedBox(height: 8),
                _InvoiceDetailSummaryCard(
                  item: item,
                  payable: canOpenPayment,
                  showUsd: false,
                ),
                const SizedBox(height: 12),
              ],
              if (earlyPaymentBenefit != null) ...[
                EarlyPaymentBenefitCard(
                  benefit: earlyPaymentBenefit,
                  selecting: _isSelectingEarlyPaymentBenefit,
                  onChoose: earlyPaymentBenefit.canSelect
                      ? () =>
                            _showEarlyPaymentBenefitChoice(earlyPaymentBenefit)
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              if (isPaymentReview) ...[
                const _InvoicePaymentReviewBanner(),
                const SizedBox(height: 12),
              ],
              if (showBankQrRateBanner) ...[
                const _InvoiceBankQrRateBanner(),
                const SizedBox(height: 12),
              ],
              if (paymentSummary != null && paymentSummary.isPartial) ...[
                ClientPaymentSummaryPanel(
                  summary: paymentSummary,
                  terminalRefund: const {
                    'cancelled',
                    'refunded',
                  }.contains(item.status.toLowerCase()),
                ),
                const SizedBox(height: 12),
              ],
              _buildSection(tr(context, ru: 'Данные счёта', zh: '账单信息'), [
                if (item.createdAt != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Дата выставления', zh: '出账日期'),
                    df.format(item.createdAt!),
                  ),
                if (item.paidAt != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Дата оплаты', zh: '付款日期'),
                    df.format(item.paidAt!),
                  ),
                if (item.arrivalDate != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Дата прибытия', zh: '到货日期'),
                    df.format(item.arrivalDate!),
                  ),
                if (!widget.postDelivery &&
                    !item.isPost &&
                    item.arrivalMarket?.trim().isNotEmpty == true)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Рынок прибытия', zh: '到货市场'),
                    isZh(context) &&
                            item.arrivalMarketZh?.trim().isNotEmpty == true
                        ? item.arrivalMarketZh!.trim()
                        : cargoInvoiceMarket(context, item.arrivalMarket!),
                  ),
                _buildStatusInfoRow(
                  context,
                  onTap: () => _showInvoiceStatusTimeline(invoiceStatuses),
                ),
              ]),
              if (int.tryParse(item.id) case final invoiceId?
                  when !widget.postDelivery)
                ClientCarrierTrackingPanel(
                  target: (assemblyId: null, invoiceId: invoiceId),
                  boxes: item.boxes,
                  margin: const EdgeInsets.only(top: 12),
                ),
              const SizedBox(height: 12),
              _buildSection(tr(context, ru: 'Курсы по счёту', zh: '账单汇率'), [
                if (item.clientRubRate != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Доллар / рубль', zh: '美元 / 卢布'),
                    '1 \$ = ${formatCargoInvoiceAmount(item.clientRubRate!)} ₽',
                  ),
                if (item.clientCnyRubRate != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Юань / рубль', zh: '人民币 / 卢布'),
                    "1 ¥ = ${NumberFormat.decimalPatternDigits(locale: 'ru', decimalDigits: 4).format(item.clientCnyRubRate!)} ₽",
                  )
                else if (item.clientYuanRate != null)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Курс \$/юань', zh: '美元兑人民币汇率'),
                    item.clientYuanRate!.toStringAsFixed(4),
                  ),
              ]),
              const SizedBox(height: 12),
              if (item.totalTracks > 0 ||
                  item.assemblyIds.isNotEmpty ||
                  item.placesCount > 0 ||
                  item.weight > 0 ||
                  item.volume > 0)
                _buildCargoSummary(item),
              if (item.boxes.isNotEmpty || item.scalePhotoUrls.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildBoxesSection(item, packagingBreakdown),
              ],
              const SizedBox(height: 12),
              _buildSection(tr(context, ru: 'Расчёт суммы', zh: '费用计算'), [
                if (item.tariffName case final tariff? when tariff.isNotEmpty)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Тариф', zh: '费率'),
                    tariff,
                  ),
                if (item.clientPricePerKg != null && item.clientPricePerKg! > 0)
                  _buildInfoRow(
                    context,
                    tr(
                      context,
                      ru: 'Тариф за $rateUnit',
                      en: '$rateUnit rate',
                      be: 'Тарыф за $rateUnit',
                      zh: '每$rateUnit费率',
                    ),
                    '${cargoInvoiceUsdAmount(item.clientPricePerKg!)} / $rateUnit',
                  ),
                if (item.packagingSurchargePerKg > 0)
                  _buildPackagingSurchargeBlock(context, item),
                if (item.photoReportCoefficient != null &&
                    item.photoReportCoefficient! > 1.0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Коэфф. фото', zh: '拍照系数'),
                    '×${item.photoReportCoefficient!.toStringAsFixed(2)}',
                  ),
                if (item.clientPricePerKgWithPhoto != null &&
                    item.clientPricePerKgWithPhoto! > 0 &&
                    item.clientPricePerKgWithPhoto != item.clientPricePerKg)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Итоговый тариф', zh: '最终费率'),
                    '\$${item.clientPricePerKgWithPhoto!.toStringAsFixed(2)}/$rateUnit',
                  ),
                if (item.shippingCost != null && item.shippingCost! > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Доставка по тарифу', zh: '运费'),
                    cargoInvoiceUsdAmount(item.shippingCost!),
                  ),
                if (item.photoReportCostUsd > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Фотоотчёты, итог', zh: '拍照报告合计'),
                    cargoInvoiceUsdAmount(item.photoReportCostUsd),
                  ),
                for (final charge in item.photoReportCharges)
                  _buildInfoRow(
                    context,
                    tr(
                      context,
                      ru: 'Фотоотчёт · ${charge.trackNumber}',
                      en: 'Photo report · ${charge.trackNumber}',
                      be: 'Фотасправаздача · ${charge.trackNumber}',
                      zh: '拍照报告 · ${charge.trackNumber}',
                    ),
                    cargoInvoiceUsdAmount(charge.amountUsd),
                  ),
                if (item.transshipmentCost != null &&
                    item.transshipmentCost! > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Разгрузка', zh: '卸货'),
                    cargoInvoiceUsdAmount(item.transshipmentCost!),
                  ),
                ..._buildInvoicePackagingRows(item, packagingBreakdown),
                if (item.insuranceCostClient != null &&
                    item.insuranceCostClient! > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Страховка', zh: '保险'),
                    cargoInvoiceUsdAmount(item.insuranceCostClient!),
                  )
                else if (item.insuranceCost != null && item.insuranceCost! > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Страховка', zh: '保险'),
                    cargoInvoiceUsdAmount(item.insuranceCost!),
                  ),
                if (item.discountAmount != null && item.discountAmount! > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Скидка', zh: '折扣'),
                    '−\$${item.discountAmount!.toStringAsFixed(2)}',
                  ),
                if (item.bonusKgApplied > 0)
                  _buildInfoRow(
                    context,
                    tr(context, ru: 'Бонусные кг', zh: '奖励公斤'),
                    '−${item.bonusKgApplied.toStringAsFixed(2)} ${cargoInvoiceKg(context)}',
                  ),
              ], total: cargoInvoiceUsdAmount(item.totalCostUsd)),
              if (item.tkWaybillPhotoUrl != null) ...[
                const SizedBox(height: 12),
                _buildMediaSection(item),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnknownBonus(_PendingInvoiceBonus operation) {
    return PopScope(
      canPop: !_isApplyingBonus,
      child: CargoPaymentSheet(
        compact: true,
        title: tr(
          context,
          ru: 'Счёт ${widget.item.invoiceNumber}',
          en: 'Invoice ${widget.item.invoiceNumber}',
          be: 'Рахунак ${widget.item.invoiceNumber}',
          zh: '账单 ${widget.item.invoiceNumber}',
        ),
        footer: ReferralAction(
          label: tr(context, ru: 'Проверить счёт', zh: '查询账单'),
          icon: 'referralRetry',
          busy: _isApplyingBonus,
          onPressed: _isApplyingBonus ? null : () => _verifyBonus(operation),
        ),
        child: InvoiceBonusUnknownPanel(amount: operation.amount),
      ),
    );
  }

  Widget _buildStatusInfoRow(
    BuildContext context, {
    required VoidCallback onTap,
  }) {
    final design = CargoDesign(context);
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(39),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        foregroundColor: design.ink,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onTap,
      child: Row(
        spacing: 8,
        children: [
          CargoIcon('trackSortClock', width: 16, color: design.ink),
          Expanded(
            child: Text(
              tr(context, ru: 'История статусов', zh: '状态记录'),
              style: design.text(14, FontWeight.w800),
            ),
          ),
          CargoIcon('chevron', width: 12, color: design.secondary),
        ],
      ),
    );
  }

  Widget _buildCargoSummary(InvoiceItem invoice) {
    final design = CargoDesign(context);
    final results = [
      if (invoice.totalTracks == 0 || invoice.assemblyIds.length > 1)
        for (final id in invoice.assemblyIds)
          ref.watch(invoiceAssemblyTrackCountProvider(id)).asData?.value,
    ];
    final trackCount = results.isEmpty
        ? '${invoice.totalTracks}'
        : results.any((count) => count == null)
        ? '—'
        : '${results.fold(0, (sum, count) => sum + count!)}';
    final totals = [
      (tr(context, ru: 'Трек-номера', zh: '运单'), trackCount),
      (tr(context, ru: 'Места', zh: '件数'), '${invoice.placesCount}'),
      (
        tr(context, ru: 'Общий вес', zh: '总重量'),
        cargoInvoiceWeight(context, invoice.weight),
      ),
    ];
    final measurements = [
      if (invoice.volume > 0)
        (
          tr(context, ru: 'Объём', zh: '体积'),
          cargoInvoiceVolume(context, invoice.volume),
        ),
      if (invoice.weight > 0 && invoice.volume > 0)
        (
          tr(context, ru: 'Плотность', zh: '密度'),
          cargoInvoiceDensity(context, invoice.weight / invoice.volume),
        ),
    ];
    Widget row(List<(String, String)> values) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: VerticalDivider(width: 1, color: design.border),
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 8, right: 6),
                child: _InvoiceSmallAmount(
                  label: values[i].$1,
                  value: values[i].$2,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return _InvoiceSectionCard(
      title: tr(context, ru: 'Груз', zh: '货物'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(totals),
            if (measurements.isNotEmpty) ...[
              Divider(height: 18, color: design.border),
              row(measurements),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBoxesSection(
    InvoiceItem item,
    List<InvoicePackagingUsage> packagingBreakdown,
  ) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Text(
          tr(context, ru: 'Коробки', zh: '箱件'),
          style: design.text(17, FontWeight.w800, lineHeight: 22),
        ),
        if (item.boxes.isEmpty)
          _buildScalePhotoCard(item, item.scalePhotoUrls)
        else
          for (final box in item.boxes)
            _buildInvoiceBoxCard(
              item,
              box,
              packagingBreakdown
                  .where((usage) => usage.boxId == box.id)
                  .toList(),
            ),
      ],
    );
  }

  Widget _buildInvoiceBoxCard(
    InvoiceItem item,
    Box box,
    List<InvoicePackagingUsage> packaging,
  ) {
    final design = CargoDesign(context);
    final expanded = _expandedBoxIds.contains(box.id);
    final photoUrls = box.photos
        .map((photo) => photo.url)
        .where((url) => url.isNotEmpty)
        .toList(growable: false);
    final title = tr(
      context,
      ru: 'Коробка №${box.number}',
      en: 'Box №${box.number}',
      be: 'Скрынка №${box.number}',
      zh: '${box.number} 号箱',
    );
    final dimensions = box.height > 0 && box.width > 0 && box.length > 0
        ? cargoInvoiceDimensions(context, box)
        : null;
    final weight = box.weight > 0
        ? cargoInvoiceWeight(context, box.weight)
        : null;
    final subtitle = [
      if (weight != null) weight,
      if (dimensions != null) dimensions,
    ].join(' · ');
    return Container(
      decoration: design.box(color: cargoInvoiceInset(context), radius: 13),
      child: ExpansionTile(
        key: PageStorageKey((item.id, box.id)),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(11, 0, 11, 11),
        collapsedIconColor: design.secondary,
        iconColor: design.secondary,
        minTileHeight: expanded ? 49 : 59,
        onExpansionChanged: (open) => setState(() {
          if (open) {
            _expandedBoxIds.add(box.id);
          } else {
            _expandedBoxIds.remove(box.id);
          }
        }),
        title: Text(title, style: design.text(15, FontWeight.w800)),
        subtitle: !expanded && subtitle.isNotEmpty
            ? Text(
                subtitle,
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              )
            : null,
        children: [
          Divider(height: 1, color: design.border),
          const SizedBox(height: 9),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              if (photoUrls.isNotEmpty)
                _buildScalePhotoCard(item, photoUrls, boxTitle: title),
              _buildInvoiceBoxMetrics(box, weight, dimensions),
              if (packaging.isNotEmpty ||
                  box.packagingUsages.isNotEmpty ||
                  box.packagingTypes.isNotEmpty) ...[
                Text(
                  tr(context, ru: 'Упаковка', zh: '包装'),
                  style: design.text(14, FontWeight.w800, lineHeight: 19),
                ),
                _buildInvoiceBoxPackaging(box, packaging),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceBoxMetrics(Box box, String? weight, String? dimensions) {
    final design = CargoDesign(context);
    final rows = [
      [
        if (weight != null) (tr(context, ru: 'Вес', zh: '重量'), weight),
        if (dimensions != null)
          (tr(context, ru: 'Габариты', zh: '尺寸'), dimensions),
      ],
      [
        if (box.volume > 0)
          (
            tr(context, ru: 'Объём', zh: '体积'),
            cargoInvoiceVolume(context, box.volume),
          ),
        if (box.density > 0)
          (
            tr(context, ru: 'Плотность', zh: '密度'),
            cargoInvoiceDensity(context, box.density),
          ),
      ],
    ].where((row) => row.isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: design.box(radius: 12),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: design.border,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: IntrinsicHeight(
                child: Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < rows[i].length; j++) ...[
                      if (j > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: VerticalDivider(
                            width: 1,
                            color: design.border,
                          ),
                        ),
                      Expanded(
                        child: _InvoiceSmallAmount(
                          label: rows[i][j].$1,
                          value: rows[i][j].$2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInvoiceBoxPackaging(Box box, List<InvoicePackagingUsage> usage) {
    final design = CargoDesign(context);
    final chinese = isZh(context);
    final rows = [
      if (usage.isNotEmpty)
        for (final item in usage)
          (
            item.displayName(chinese: chinese),
            '${item.quantityDisplay(chinese: chinese)} × ${cargoInvoiceUsdAmount(item.clientUnitCost)}',
            cargoInvoiceUsdAmount(item.effectiveClientTotalCost),
          )
      else if (box.packagingUsages.isNotEmpty)
        for (final item in box.packagingUsages) (item.displayValue, null, null)
      else
        for (final name in box.packagingTypes) (name, null, null),
    ];
    return Container(
      decoration: design.box(radius: 9),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(height: 1, indent: 9, endIndent: 9, color: design.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              child: Row(
                spacing: 7,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rows[i].$1,
                          style: design.text(
                            13,
                            FontWeight.w700,
                            lineHeight: 17,
                          ),
                        ),
                        if (rows[i].$2 case final detail?)
                          Text(
                            detail,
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
                  if (rows[i].$3 case final total?)
                    Text(
                      total,
                      style: design.text(14, FontWeight.w800, lineHeight: 19),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScalePhotoCard(
    InvoiceItem item,
    List<String> urls, {
    String? boxTitle,
  }) {
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Фото с весов', zh: '称重照片');
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openInvoicePhotos(
          item,
          urls,
          0,
          boxTitle == null ? title : '$title · $boxTitle',
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 7, 6),
          child: Row(
            spacing: 11,
            children: [
              _invoiceThumbnail(urls.first, width: 98, height: 76),
              Expanded(
                child: Text(
                  title,
                  style: design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ),
              CargoIcon('invoicePhotoZoom', width: 19, color: design.secondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _invoiceThumbnail(
    String url, {
    required double width,
    required double height,
  }) {
    final design = CargoDesign(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AuthenticatedImage.network(
        ApiConfig.getMediaUrl(url),
        width: width,
        height: height,
        cacheWidth: 240,
        cacheHeight: 240,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, _, _) => Container(
          width: width,
          height: height,
          color: design.muted,
          child: Icon(Icons.broken_image_outlined, color: design.secondary),
        ),
      ),
    );
  }

  Widget _buildMediaSection(InvoiceItem item) {
    final design = CargoDesign(context);
    final url = item.tkWaybillPhotoUrl;
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    final title = tr(context, ru: 'Накладная ТК', zh: '承运运单');
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openInvoicePhotos(item, [url], 0, title),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 7, 6),
          child: Row(
            spacing: 11,
            children: [
              _invoiceThumbnail(url, width: 98, height: 76),
              Expanded(
                child: Text(
                  title,
                  style: design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ),
              Icon(Icons.zoom_in_rounded, size: 19, color: design.secondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children, {String? total}) {
    if (children.isEmpty) return const SizedBox.shrink();
    return _InvoiceSectionCard(
      title: title,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i != 0)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: CargoDesign(context).border,
              ),
            children[i],
          ],
          if (total != null) ...[
            CargoPerforation(
              background: CargoDesign(context).surface,
              height: 10,
            ),
            _buildInfoRow(
              context,
              tr(context, ru: 'Итого', zh: '合计'),
              total,
              isTotal: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value, {
    bool isTotal = false,
  }) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 35),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            spacing: 9,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: design.text(
                    13,
                    isTotal ? FontWeight.w700 : FontWeight.w600,
                    color: isTotal ? design.ink : design.secondary,
                    lineHeight: 18,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .6,
                ),
                child: Text(
                  value,
                  style: design.text(
                    14,
                    isTotal ? FontWeight.w800 : FontWeight.w700,
                    lineHeight: 19,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPackagingSurchargeBlock(BuildContext context, InvoiceItem item) {
    final perKg = item.packagingSurchargePerKg;
    final total = item.packagingSurchargeTotal;
    final details = item.applicablePackagingSurcharges
        .map(
          (row) =>
              '${cargoInvoiceSurchargeName(context, row)} +\$${row.amount.toStringAsFixed(2)}/${cargoInvoiceKg(context)}',
        )
        .join(', ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInfoRow(
            context,
            tr(context, ru: 'Доплата за упаковку', zh: '包装附加费'),
            '+\$${perKg.toStringAsFixed(2)}/${cargoInvoiceKg(context)}',
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              total > 0
                  ? tr(
                      context,
                      ru: '$details · в доставке ≈ \$${total.toStringAsFixed(2)}',
                      en: '$details · delivery \$ ${total.toStringAsFixed(2)}',
                      be: '$details · ў дастаўцы ≈ \$${total.toStringAsFixed(2)}',
                      zh: '$details · 运费中约含 \$${total.toStringAsFixed(2)}',
                    )
                  : details,
              style: const TextStyle(
                color: Color(0xFF888888),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildInvoicePackagingRows(
    InvoiceItem item,
    List<InvoicePackagingUsage> packagingBreakdown,
  ) {
    final total =
        item.resolvedPackagingCostTotal ??
        (item.hasDetailedPackagingUsage
            ? item.packagingUsageClientTotal
            : null);
    final visibleBoxIds = item.boxes.map((box) => box.id).toSet();
    final unassignedUsage = packagingBreakdown.where(
      (usage) => !visibleBoxIds.contains(usage.boxId),
    );
    final legacyNames =
        !item.hasDetailedPackagingUsage &&
            item.boxes.every((box) => box.packagingTypes.isEmpty)
        ? item.packagingNames
        : '';
    final label = tr(context, ru: 'Упаковка', zh: '包装');
    final chinese = isZh(context);

    return [
      if (total != null)
        _buildInfoRow(context, label, cargoInvoiceUsdAmount(total)),
      for (final usage in unassignedUsage)
        _buildInfoRow(
          context,
          '${usage.displayName(chinese: chinese)} × ${usage.quantityDisplay(chinese: chinese)}',
          cargoInvoiceUsdAmount(usage.effectiveClientTotalCost),
        ),
      if (legacyNames.isNotEmpty)
        _buildInfoRow(
          context,
          total == null ? label : tr(context, ru: 'Материалы', zh: '包装材料'),
          legacyNames,
        ),
    ];
  }
}
