import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'catalog.dart';
import 'progress.dart';
import 'warehouse_art.dart';

const _title = TextStyle(
  color: warehouseInk,
  fontSize: 19,
  height: 1.15,
  fontWeight: FontWeight.w800,
);
const _body = TextStyle(
  color: Color(0xff45665e),
  fontSize: 14,
  height: 1.32,
  fontWeight: FontWeight.w500,
);

String russianCoinWord(int n) {
  if (n % 100 >= 11 && n % 100 <= 14) return 'монет';
  return switch (n % 10) {
    1 => 'монета',
    2 || 3 || 4 => 'монеты',
    _ => 'монет',
  };
}

String _count(int n) => '$n ${russianCoinWord(n)}';

String walletMessage(BuildContext context, WalletFault? error) {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  return switch (error) {
    WalletFault.disabled => t(
      'Агент пока не включил обмен. Монеты можно тратить в магазине.',
      '代理尚未开启兑换，金币可在商店使用。',
    ),
    WalletFault.expired => t(
      'Сессия истекла. Войдите в кабинет заново.',
      '登录已过期，请重新登录。',
    ),
    WalletFault.forbidden => t(
      'Этот код клиента недоступен. Выберите другой код в кабинете.',
      '当前客户编号不可用，请返回账户切换。',
    ),
    WalletFault.changed => t(
      'Баланс изменился. Проверьте его перед новой операцией.',
      '余额已更新，请核对后再操作。',
    ),
    WalletFault.conflict => t(
      'Операция не подтверждена. Проверьте баланс.',
      '操作尚未确认，请检查余额。',
    ),
    WalletFault.alreadyOwned => t('Эта покупка у вас уже есть.', '您已购买该物品。'),
    WalletFault.invalid => t(
      'Товар сейчас недоступен. Выберите другой.',
      '该商品暂时无法购买，请选择其他商品。',
    ),
    WalletFault.insufficient => t(
      'Монет пока не хватает. Выполните задания Коробыша.',
      '金币不足，可完成小龙的每日任务。',
    ),
    WalletFault.saveFailed => t(
      'Не удалось сохранить прогресс. Проверьте свободное место на устройстве.',
      '进度未保存，请检查设备存储空间。',
    ),
    WalletFault.unconfirmed => t(
      'Ответ не получен. Проверьте результат перед следующей покупкой или обменом.',
      '尚未收到回复，请先核对结果再购买或兑换。',
    ),
    WalletFault.busy => t('Проверяем баланс…', '正在核对余额…'),
    _ => t(
      'Не удалось проверить баланс. Проверьте соединение и обновите данные.',
      '无法核对余额，请检查网络并刷新。',
    ),
  };
}

/// Replaces the plain balance row only in a connected game. Exchange always
/// opens a review step. Neither the card nor a balance refresh writes a debit.
class WalletEntry extends StatelessWidget {
  const WalletEntry({super.key, required this.game, required this.changed});
  final GameProgress game;
  final VoidCallback changed;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final review = game.pendingWallet || !game.walletReady;
    final title = game.walletBusy
        ? walletMessage(context, WalletFault.busy)
        : game.recoveredExchange
        ? t('Зачислен 1 бонусный кг', '已到账 1 奖励公斤')
        : review
        ? t('Проверить баланс', '核对余额')
        : t(_count(game.coins), '${game.coins} 金币');
    final hint = game.pendingWallet
        ? t('Проверить операцию', '核对操作结果')
        : !game.walletReady
        ? t('Кошелёк Коробыша', '小龙钱包')
        : game.walletEnabled
        ? t('Обменять на бонусные кг', '兑换奖励公斤')
        : t('Обмен пока закрыт', '兑换暂未开启');
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: warehouseInk,
      child: InkWell(
        key: const ValueKey('wallet-entry'),
        onTap: game.walletBusy
            ? null
            : () async {
                await showModalBottomSheet<void>(
                  context: context,
                  useRootNavigator: false,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: warehousePaper,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                  ),
                  builder: (_) => _WalletReview(
                    game: game,
                    changed: () {
                      if (context.mounted) changed();
                    },
                  ),
                );
                if (context.mounted) changed();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 13),
          child: Row(
            children: [
              const WarehouseArt.hud(4, width: 43),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _title.copyWith(color: Colors.white)),
                    const SizedBox(height: 3),
                    Text(
                      hint,
                      style: _body.copyWith(
                        fontSize: 13,
                        color: warehouseGold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletReview extends StatefulWidget {
  const _WalletReview({required this.game, required this.changed});
  final GameProgress game;
  final VoidCallback changed;
  @override
  State<_WalletReview> createState() => _WalletReviewState();
}

class _WalletReviewState extends State<_WalletReview> {
  bool loading = false, writing = false, success = false;
  late final String? purchase = widget.game.pendingOrder?.item;
  int version = 0;
  WalletFault? fault;

  @override
  void initState() {
    super.initState();
    if (purchase == null &&
        widget.game.recoveredExchange &&
        !widget.game.pendingWallet) {
      success = true;
      widget.game.acknowledgeExchange();
    } else {
      _check();
    }
  }

  Future<void> _check() async {
    setState(() {
      loading = true;
      fault = null;
    });
    final game = widget.game;
    final changed = widget.changed;
    final applied = await game.refreshWallet();
    // The parent balance can still update after this sheet has closed.
    changed();
    if (!mounted) return;
    setState(() {
      version = game.walletVersion;
      success = purchase == null ? game.recoveredExchange : applied;
      if (success && purchase == null) game.acknowledgeExchange();
      fault = game.walletFailure;
      loading = false;
    });
  }

  Future<void> _submit([WalletOrder? order]) async {
    if (loading || writing || success) return;
    setState(() => writing = true);
    final game = widget.game;
    final changed = widget.changed;
    final applied = order == null
        ? await game.spendWallet(version: version)
        : await game.retryWallet(order);
    changed();
    if (!mounted) return;
    setState(() {
      writing = false;
      success = applied;
      fault = applied ? null : game.walletFailure ?? WalletFault.busy;
    });
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final game = widget.game;
    const cost = GameProgress.ratio;
    final order = game.pendingOrder;
    final item = purchase;
    final purchaseLabel = switch (item) {
      null => null,
      'rent' => t('Аренда склада · 100 монет', '仓库租金 · 100 金币'),
      'dispatch' => t('Перевозчик · 15 монет', '承运人 · 15 金币'),
      _ => _goodsLabel(context, Goods.values.byName(item)),
    };
    final ready = item == null && game.walletEnabled && game.coins >= cost;
    final retry =
        !success &&
        (game.pendingWallet ||
            !game.walletReady ||
            (item == null && (fault != null || !game.walletEnabled)));
    final title = item != null
        ? (success
              ? t('Покупка подтверждена', '购买已确认')
              : t('Проверка покупки', '核对购买'))
        : success
        ? t('Зачислен 1 бонусный кг', '已到账 1 奖励公斤')
        : t('Обмен монет', '金币兑换');
    final copy = success && item != null
        ? t('Покупка учтена на вашем складе.', '购买已计入您的仓库。')
        : success
        ? t(
            'Монеты списаны. Бонус зачислен на баланс в личном кабинете.',
            '金币已扣除，奖励已存入您的账户。',
          )
        : loading
        ? t('Проверяем баланс…', '正在核对余额…')
        : game.canRetryWallet
        ? t(
            'Сервер пока не подтвердил операцию. Можно проверить ещё раз или повторить тот же запрос. Повторного списания не будет.',
            '服务器尚未确认。可再次核对或重试同一笔操作，不会重复扣款。',
          )
        : fault != null || !game.walletReady
        ? walletMessage(context, fault)
        : !game.walletEnabled
        ? walletMessage(context, WalletFault.disabled)
        : !ready
        ? tr(
            context,
            ru: 'До обмена осталось собрать ${_count(cost - game.coins)}. Зарабатывайте монеты в играх и в гостях.',
            en: 'Collect ${_count(cost - game.coins)} more to redeem. Earn coins by playing games and visiting friends.',
            be: 'Да абмену засталося сабраць ${_count(cost - game.coins)}. Зарабляйце манеты ў гульнях і ў гасцях.',
            zh: '还差 ${cost - game.coins} 金币，可通过游戏和拜访获得。',
          )
        : tr(
            context,
            ru: 'Спишем 1 000 монет с этого кода клиента и зачислим 1 бонусный кг на баланс в кабинете. Останется ${_count(game.coins - cost)}.',
            en: 'We will deduct 1 000 coins from this customer code and credit 1 bonus kg to your account. Remaining balance: ${_count(game.coins - cost)}.',
            be: 'Спішам 1 000 манет з гэтага кода кліента і залічым 1 бонусны кг на баланс у кабінеце. Застанецца ${_count(game.coins - cost)}.',
            zh: '将从当前客户编号扣除 1,000 金币，账户将增加 1 奖励公斤。兑换后剩余 ${game.coins - cost} 金币。',
          );
    return PopScope(
      canPop: !writing,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: _title.copyWith(fontSize: 24)),
                  ),
                  IconButton(
                    tooltip: t('Закрыть', '关闭'),
                    onPressed: writing ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: warehouseInk),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (purchaseLabel != null)
                Text(purchaseLabel, style: _title)
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xff1e735e), warehouseInk],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              const WarehouseArt.hud(4, width: 56),
                              const SizedBox(height: 7),
                              Text(
                                t('1 000 монет', '1,000 金币'),
                                textAlign: TextAlign.center,
                                style: _title.copyWith(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          success
                              ? Icons.check_circle_rounded
                              : Icons.arrow_forward_rounded,
                          color: warehouseGold,
                          size: 29,
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              const WarehouseArt.zone(5, width: 76),
                              const SizedBox(height: 7),
                              Text(
                                t('1 бонусный кг', '1 奖励公斤'),
                                textAlign: TextAlign.center,
                                style: _title.copyWith(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (!loading && game.walletReady)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    tr(
                      context,
                      ru: 'Баланс  ·  ${_count(game.coins)}',
                      zh: '余额  ·  ${game.coins} 金币',
                      en: 'Balance  ·  ${_count(game.coins)}',
                      be: 'Баланс  ·  ${_count(game.coins)}',
                    ),
                    style: _title.copyWith(fontSize: 16),
                  ),
                ),
              Semantics(liveRegion: true, child: Text(copy, style: _body)),
              const SizedBox(height: 18),
              if (!loading)
                FilledButton(
                  key: const ValueKey('wallet-confirm'),
                  onPressed: writing
                      ? null
                      : success
                      ? () => Navigator.pop(context)
                      : retry
                      ? _check
                      : ready
                      ? _submit
                      : () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: warehouseJade,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: warehouseInk,
                    disabledBackgroundColor: warehouseSky,
                    minimumSize: const Size(44, 48),
                  ),
                  child: Text(
                    writing
                        ? t('Проверяем операцию…', '正在确认操作…')
                        : success
                        ? t('Готово', '完成')
                        : retry
                        ? t('Проверить снова', '重新核对')
                        : ready
                        ? t('Обменять 1 000 монет', '兑换 1,000 金币')
                        : t('Понятно', '知道了'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              if (!loading &&
                  !writing &&
                  !success &&
                  order != null &&
                  game.canRetryWallet)
                TextButton(
                  key: const ValueKey('wallet-repeat'),
                  onPressed: () => _submit(order),
                  style: TextButton.styleFrom(foregroundColor: warehouseJade),
                  child: Text(
                    order.exchange
                        ? t('Повторить этот обмен', '重试本次兑换')
                        : t('Повторить эту покупку', '重试本次购买'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _goodsLabel(BuildContext context, Goods item) =>
      '${goodsTitle(context, item)} · ${tr(context, ru: _count(item.price), be: 'Манет: ${item.price}', en: 'Coins: ${item.price}', zh: '${item.price} 金币')}';
}

/// The purchase dialog has already shown the item and exact price. Keep the
/// parent route and the game session alive until the result is reconciled.
Future<bool> purchaseFromWallet(
  BuildContext context,
  GameProgress game,
  String item,
  int version,
  VoidCallback changed,
) async {
  if (game.walletBusy || !game.walletReady) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          walletMessage(
            context,
            game.walletBusy ? WalletFault.busy : game.walletFailure,
          ),
        ),
      ),
    );
    return false;
  }
  final result = game.spendWallet(item: item, version: version);
  final accepted = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: false,
    builder: (dialog) => FutureBuilder<bool>(
      future: result,
      builder: (context, snapshot) {
        String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
        final done = snapshot.connectionState == ConnectionState.done;
        if (done && snapshot.data == true) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (dialog.mounted && ModalRoute.isCurrentOf(dialog) == true) {
              Navigator.pop(dialog, true);
            }
          });
        }
        return PopScope(
          canPop: done,
          child: AlertDialog(
            backgroundColor: warehousePaper,
            content: Text(
              done && snapshot.data != true
                  ? walletMessage(context, game.walletFailure)
                  : t('Проверяем покупку…', '正在核对购买…'),
              style: _body,
            ),
            actions: done && snapshot.data != true
                ? [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      style: TextButton.styleFrom(
                        foregroundColor: warehouseJade,
                      ),
                      child: Text(t('Закрыть', '关闭')),
                    ),
                  ]
                : null,
          ),
        );
      },
    ),
  );
  if (context.mounted && accepted != true) changed();
  return accepted == true;
}
