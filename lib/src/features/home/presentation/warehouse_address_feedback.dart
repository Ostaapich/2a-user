import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';

enum WarehouseAddressTone {
  neutral('warehouseScan', 0xFFF5F2EB, 0xFF2D2A25, 0xFF292822, 0xFFF7F3EC),
  success('warehouseCheck', 0xFFDEF1E5, 0xFF1A382B, 0xFF206148, 0xFFA4E5BB),
  warning('warehouseWarning', 0xFFFFF0D1, 0xFF412A14, 0xFF815000, 0xFFFFD794),
  error('warehouseError', 0xFFFBE6E3, 0xFF432425, 0xFFA03436, 0xFFFFB2AC),
  info('warehouseBrowser', 0xFFE1EFFB, 0xFF23384B, 0xFF225C98, 0xFFBEDDF6);

  const WarehouseAddressTone(
    this.icon,
    this._lightFill,
    this._darkFill,
    this._lightInk,
    this._darkInk,
  );

  final String icon;
  final int _lightFill;
  final int _darkFill;
  final int _lightInk;
  final int _darkInk;

  Color fill(CargoDesign design) => Color(design.dark ? _darkFill : _lightFill);
  Color ink(CargoDesign design) => Color(design.dark ? _darkInk : _lightInk);
}

Color warehouseAddressSecondary(CargoDesign design) =>
    design.palette?.secondary ??
    (design.dark ? const Color(0xFFCFC7BB) : design.secondary);
