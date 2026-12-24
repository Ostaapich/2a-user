import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_store_api.dart';

final otcommerceStoreTabProvider =
    NotifierProvider<OtcommerceStoreTabController, OtcommerceStoreTab>(
      OtcommerceStoreTabController.new,
    );

class OtcommerceStoreTabController extends Notifier<OtcommerceStoreTab> {
  @override
  OtcommerceStoreTab build() {
    ref.watch(otcommerceIdentityProvider);
    return OtcommerceStoreTab.home;
  }

  void select(OtcommerceStoreTab tab) => state = tab;
}

/// A request counter keeps the catalog sheet owned by the mounted store screen.
final otcommerceCatalogOpenRequestProvider =
    NotifierProvider<OtcommerceCatalogOpenRequestController, int>(
      OtcommerceCatalogOpenRequestController.new,
    );

class OtcommerceCatalogOpenRequestController extends Notifier<int> {
  @override
  int build() => 0;

  void open() => state++;
}

// Keep the two stacks independent when POST opens above an existing Cargo page.
final _postTabs =
    NotifierProvider<OtcommerceStoreTabController, OtcommerceStoreTab>(
      OtcommerceStoreTabController.new,
    );
final _postRequests =
    NotifierProvider<OtcommerceCatalogOpenRequestController, int>(
      OtcommerceCatalogOpenRequestController.new,
    );

NotifierProvider<OtcommerceStoreTabController, OtcommerceStoreTab> storeTabsFor(
  bool post,
) => post ? _postTabs : otcommerceStoreTabProvider;

NotifierProvider<OtcommerceCatalogOpenRequestController, int>
catalogRequestsFor(bool post) =>
    post ? _postRequests : otcommerceCatalogOpenRequestProvider;

String storeLocation(String path, {required bool post}) =>
    post ? '$path?delivery=post' : path;
