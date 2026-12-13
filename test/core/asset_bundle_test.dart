import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundle includes current refresh and Alipay assets without legacy PNGs',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final paths = manifest.listAssets().toSet();
      expect(
        paths,
        containsAll([
          'assets/images/refreshComplete.svg',
          'assets/images/refreshParcel.svg',
          for (var page = 1; page <= 3; page++)
            'assets/images/cargo_home/selfBuyoutAlipay$page.png',
        ]),
      );
      expect(paths, isNot(contains('assets/images/promo_slider_bg.png')));
      expect(
        paths,
        isNot(
          contains(
            'assets/images/self_buyout_alipay_receive_qr_instruction.png',
          ),
        ),
      );
    },
  );
}
