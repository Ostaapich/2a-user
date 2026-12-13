import '../../more/domain/menu_search.dart';

/// Cargo destinations use one set of outline assets, including in search
/// results and when the client also has access to POST.
abstract final class CargoNavigationIcons {
  static const home = 'navHome';
  static const photos = 'profilePhoto';
  static const tracks = 'profileDelivery';
  static const invoices = 'selfBuyoutReceipt';
  static const support = 'helpChat';
  static const more = 'navMore';

  static String menu(MenuSearchEntry entry) => switch (entry) {
    MenuSearchEntry.support => support,
    MenuSearchEntry.paymentChat => 'navPaymentChat',
    MenuSearchEntry.tariffs => 'navTariffs',
    MenuSearchEntry.calculator => 'helpCalculator',
    MenuSearchEntry.unlinkedTrack => 'helpSearch',
    MenuSearchEntry.selfBuyout => 'selfBuyoutWallet',
    MenuSearchEntry.purchaseBlanks => 'procurementBlank',
    MenuSearchEntry.marketplace => 'navStore',
    MenuSearchEntry.jointPurchases => 'navJoint',
    MenuSearchEntry.translator => 'helpTranslate',
    MenuSearchEntry.profile => 'selfBuyoutUser',
    MenuSearchEntry.referral => 'profileGift',
    MenuSearchEntry.partner => 'navPartner',
    MenuSearchEntry.training => 'helpBook',
    MenuSearchEntry.rules => 'helpRules',
    MenuSearchEntry.warehouseLesson => 'helpMarker',
    MenuSearchEntry.tracksLesson => 'helpBox',
    MenuSearchEntry.assemblyLesson => 'helpLayers',
    MenuSearchEntry.news => 'helpNews',
    MenuSearchEntry.updates => 'helpRetry',
    MenuSearchEntry.sentry => 'helpInfo',
  };
}
