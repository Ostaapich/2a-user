part of 'otcommerce_store_widgets.dart';

class OtcommerceStoreGridTile extends ConsumerStatefulWidget {
  const OtcommerceStoreGridTile({
    required super.key,
    required this.product,
    required this.postDelivery,
    required this.onOpen,
  });

  final OtcommerceProduct product;
  final bool postDelivery;
  final ValueChanged<OtcommerceProduct> onOpen;

  @override
  ConsumerState<OtcommerceStoreGridTile> createState() => _StoreGridTileState();
}

class _StoreGridTileState extends ConsumerState<OtcommerceStoreGridTile> {
  OtcommerceProductCard? _card;

  Future<void> _favorite(OtcommerceProduct product, bool selected) async {
    final owner = ref.read(otcommerceIdentityProvider);
    try {
      await ref
          .read(otcommerceFavoritesProvider.notifier)
          .setFavorite(product, !selected);
    } catch (error) {
      if (!mounted || owner != ref.read(otcommerceIdentityProvider)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.product.identity;
    final favorite = ref.watch(
      otcommerceFavoriteIdsProvider.select((ids) => ids.contains(id)),
    );
    // Pagination replaces the grid delegate. Keep only a mounted tile's card,
    // and accept a new product instance even if the supplier reused its ID.
    final card = _card;
    if (card != null &&
        identical(card.product, widget.product) &&
        card.postDelivery == widget.postDelivery &&
        card.favorite == favorite) {
      return card;
    }
    return _card = OtcommerceProductCard(
      product: widget.product,
      postDelivery: widget.postDelivery,
      favorite: favorite,
      onOpen: () => widget.onOpen(widget.product),
      onFavorite: () => _favorite(widget.product, favorite),
    );
  }
}
