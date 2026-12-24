import '../../../core/models/status_timeline_entry.dart';
import '../../assemblies/domain/box.dart';
import '../../payments/data/client_payment_summary.dart';
import '../../payments/data/invoice_payment_gift.dart';
import 'early_payment_benefit.dart';

class InvoiceItem {
  final String id;
  final bool detailRequired;
  final bool isPost;
  final String invoiceNumber;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? sendDate;
  final DateTime? arrivalDate; // arrivedAt в БД
  final DateTime? paidAt; // paidAt в БД
  final String? arrivalMarket;
  final String? arrivalMarketZh;
  final String? arrivalStatus;
  final String? tariffName;
  final double? tariffBaseCost;
  final String? tariffPricingType;
  final int placesCount;
  final double density;
  final double weight;
  final double volume;
  final String? calculationMethod;
  final List<PackagingItem> packagings;
  final List<InvoicePackagingUsage> packagingUsage;
  final List<InvoicePackagingUsage> boxPackagingUsage;
  final List<InvoiceTariffPackagingSurcharge> tariffPackagingSurcharges;
  final double? packagingCostTotal;
  final double? transshipmentCost;
  final double? insuranceCost;
  final double? insurancePercent;
  final double? discountAmount;
  final double? shippingCost; // стоимость доставки $
  final double totalCostUsd;
  final double totalCostCny; // к оплате в ¥
  final double totalCostRub; // к оплате в ₽
  final double? clientRubRate; // курс $/₽
  final double? clientCnyRubRate; // курс RMB/₽ для новых счетов
  final double? clientYuanRate; // курс $/¥
  final double? photoReportCoefficient;
  final int? photoReportPricingVersion;
  final double photoReportCostUsd;
  final List<InvoicePhotoReportCharge> photoReportCharges;
  final int totalTracks;
  final Set<int> assemblyIds;
  final int tracksWithPhoto;
  final List<String> scalePhotoUrls;
  final List<Box> boxes;
  final String status;
  final String? statusName;
  final String? statusColor;
  final String? clientCode;
  final double bonusKgApplied;
  final double? clientPricePerKg;
  final String? clientPriceUnit;
  final bool clientPriceManualOverride;
  final double? clientPricePerKgWithPhoto;
  final double? insurancePercentClient;
  final double? insuranceCostClient;
  final String? tkWaybillPhotoUrl;
  // Bank QR (рубли) Sprint4: доступность и активный платёж по банковскому QR.
  final bool bankQrPaymentAvailable;
  final String? bankQrPaymentUnavailableReason;
  final int? bankQrPaymentId;
  final ClientPaymentSummary? paymentSummary;
  final ClientActiveTopUp? activeTopUp;
  final String? paymentProvider;
  final String? paymentMethod;
  final EarlyPaymentBenefit? earlyPaymentBenefit;
  final InvoicePaymentGift? paymentGift;
  final List<StatusTimelineEntry> statusHistory;

  const InvoiceItem({
    required this.id,
    this.detailRequired = false,
    this.isPost = false,
    required this.invoiceNumber,
    this.createdAt,
    this.updatedAt,
    this.sendDate,
    this.arrivalDate,
    this.paidAt,
    this.arrivalMarket,
    this.arrivalMarketZh,
    this.arrivalStatus,
    required this.status,
    this.statusName,
    this.statusColor,
    this.tariffName,
    this.tariffBaseCost,
    this.tariffPricingType,
    required this.placesCount,
    required this.density,
    required this.weight,
    required this.volume,
    this.calculationMethod,
    this.transshipmentCost,
    this.insuranceCost,
    this.insurancePercent,
    this.discountAmount,
    this.shippingCost,
    this.packagings = const [],
    this.packagingUsage = const [],
    this.boxPackagingUsage = const [],
    this.tariffPackagingSurcharges = const [],
    this.packagingCostTotal,
    this.totalCostUsd = 0,
    this.totalCostCny = 0,
    required this.totalCostRub,
    this.clientRubRate,
    this.clientCnyRubRate,
    this.clientYuanRate,
    this.photoReportCoefficient,
    this.photoReportPricingVersion,
    this.photoReportCostUsd = 0,
    this.photoReportCharges = const [],
    this.totalTracks = 0,
    this.assemblyIds = const {},
    this.tracksWithPhoto = 0,
    this.scalePhotoUrls = const [],
    this.boxes = const [],
    this.clientCode,
    this.bonusKgApplied = 0,
    this.clientPricePerKg,
    this.clientPriceUnit,
    this.clientPriceManualOverride = false,
    this.clientPricePerKgWithPhoto,
    this.insurancePercentClient,
    this.insuranceCostClient,
    this.tkWaybillPhotoUrl,
    this.bankQrPaymentAvailable = false,
    this.bankQrPaymentUnavailableReason,
    this.bankQrPaymentId,
    this.paymentSummary,
    this.activeTopUp,
    this.paymentProvider,
    this.paymentMethod,
    this.earlyPaymentBenefit,
    this.paymentGift,
    this.statusHistory = const [],
  });

  double get bonusPricePerKg {
    final shipping = shippingCost ?? 0;
    if (weight > 0 && shipping > 0) {
      final coefficient = photoReportCoefficient ?? 1;
      final divisor = photoReportPricingVersion == 1 || coefficient <= 0
          ? 1
          : coefficient;
      return shipping / divisor / weight;
    }

    final price = clientPricePerKg ?? 0;
    if (clientPriceManualOverride && clientPriceUnit == 'm3') {
      return weight > 0 ? volume * price / weight : 0;
    }
    return price;
  }

  /// The historical *PerKg field also carries volume rates. Old manual
  /// prices without an explicit unit were always entered per kilogram.
  bool get clientRatePerCubicMeter {
    if (clientPriceUnit != null) return clientPriceUnit == 'm3';
    if (clientPriceManualOverride) return false;
    return switch (calculationMethod?.trim().toLowerCase()) {
      'volume' || 'm3' || 'м3' || 'м³' || 'объем' || 'объём' => true,
      _ => false,
    };
  }

  int get billablePlacesCount => placesCount > 0 ? placesCount : 1;

  double get packagingUnitCost =>
      packagings.fold(0, (sum, packaging) => sum + packaging.cost);

  double? get resolvedPackagingCostTotal {
    final usageTotal = packagingUsageClientTotal;
    if (usageTotal > 0) return usageTotal;

    if (packagingCostTotal != null && packagingCostTotal! > 0) {
      return packagingCostTotal;
    }

    final unitCost = packagingUnitCost;
    if (unitCost <= 0) return null;

    return unitCost * billablePlacesCount;
  }

  double get packagingUsageClientTotal =>
      packagingUsage.fold(0, (sum, row) => sum + row.effectiveClientTotalCost);

  bool get hasDetailedPackagingUsage => packagingUsage.isNotEmpty;

  // Some invoices only store a total per material. Use the per-box prices
  // when they reconcile with that invoice snapshot.
  List<InvoicePackagingUsage> get packagingBreakdown {
    if (boxPackagingUsage.isEmpty || packagingUsage.isEmpty) {
      return packagingUsage;
    }
    (int, String) key(InvoicePackagingUsage row) =>
        (row.packagingTypeId, row.unitLabel);
    final assignedKeys = {
      for (final row in packagingUsage)
        if (row.boxId != null) key(row),
    };
    final totals = <(int, String), List<InvoicePackagingUsage>>{};
    final byBox = <(int, String), List<InvoicePackagingUsage>>{};
    for (final row in packagingUsage) {
      if (row.boxId == null && !assignedKeys.contains(key(row))) {
        (totals[key(row)] ??= []).add(row);
      }
    }
    for (final row in boxPackagingUsage) {
      (byBox[key(row)] ??= []).add(row);
    }
    (int, int) sums(List<InvoicePackagingUsage> rows) {
      final quantity = rows.fold(0.0, (sum, row) => sum + row.quantity);
      final cost = rows.fold(
        0.0,
        (sum, row) => sum + row.effectiveClientTotalCost,
      );
      return ((quantity * 1000000).round(), (cost * 100).round());
    }

    final reconciled = {
      for (final entry in totals.entries)
        if (byBox[entry.key] case final rows?
            when sums(rows) == sums(entry.value))
          entry.key,
    };
    return [
      for (final row in packagingUsage)
        if (!reconciled.contains(key(row))) row,
      for (final row in boxPackagingUsage)
        if (reconciled.contains(key(row))) row,
    ];
  }

  String get packagingNames => packagings
      .map((packaging) => packaging.name.trim())
      .followedBy(packagingUsage.map((row) => row.name.trim()))
      .where((name) => name.isNotEmpty)
      .toSet()
      .join(', ');

  List<InvoiceTariffPackagingSurcharge> get applicablePackagingSurcharges {
    if (tariffPricingType == 'density' ||
        tariffPackagingSurcharges.isEmpty ||
        packagingUsage.isEmpty) {
      return const [];
    }
    final usageIds = packagingUsage
        .map((row) => row.packagingTypeId)
        .where((id) => id > 0)
        .toSet();
    if (usageIds.isEmpty) return const [];
    return tariffPackagingSurcharges
        .where(
          (row) =>
              row.isActive &&
              row.amount > 0 &&
              usageIds.contains(row.packagingTypeId),
        )
        .toList(growable: false);
  }

  double get packagingSurchargePerKg =>
      applicablePackagingSurcharges.fold(0, (sum, row) => sum + row.amount);

  double get packagingSurchargeTotal {
    final photoCoeff =
        photoReportCoefficient != null && photoReportCoefficient! > 0
        ? photoReportCoefficient!
        : 1.0;
    return packagingSurchargePerKg * weight * photoCoeff;
  }

  factory InvoiceItem.fromJson(Map<String, dynamic> json) {
    final invoiceNumber =
        json['invoiceNumber'] as String? ??
        json['number'] as String? ??
        'INV-${json['id']}';
    final status = json['status'] as String? ?? 'unknown';
    final statusName = json['statusName'] as String?;
    final statusColor = json['statusColor'] as String?;

    DateTime? createdAt;
    if (json['createdAt'] != null) {
      createdAt = DateTime.tryParse(json['createdAt'].toString());
    }

    DateTime? updatedAt;
    if (json['updatedAt'] != null) {
      updatedAt = DateTime.tryParse(json['updatedAt'].toString());
    }

    DateTime? sendDate;
    if (json['sendDate'] != null) {
      sendDate = DateTime.tryParse(json['sendDate'].toString());
    }

    // arrivedAt — основное поле в Prisma, arrivalDate — fallback
    DateTime? arrivalDate;
    if (json['arrivedAt'] != null) {
      arrivalDate = DateTime.tryParse(json['arrivedAt'].toString());
    } else if (json['arrivalDate'] != null) {
      arrivalDate = DateTime.tryParse(json['arrivalDate'].toString());
    }

    // paidAt — основное поле в Prisma, paymentDate — fallback
    DateTime? paidAt;
    if (json['paidAt'] != null) {
      paidAt = DateTime.tryParse(json['paidAt'].toString());
    } else if (json['paymentDate'] != null) {
      paidAt = DateTime.tryParse(json['paymentDate'].toString());
    }

    final tariff = json['tariff'] as Map<String, dynamic>?;
    final tariffName =
        tariff?['name'] as String? ?? tariff?['nameRu'] as String?;
    final tariffBaseCost = _parseDouble(tariff?['baseCost']);

    final clientCodeData = json['clientCode'] as Map<String, dynamic>?;
    final clientCode = clientCodeData?['code'] as String?;

    final List<PackagingItem> packagings = [];
    final packagingsData = json['packagings'] as List<dynamic>? ?? [];
    for (final p in packagingsData) {
      if (p is Map<String, dynamic>) {
        final pkgType = p['packagingType'] as Map<String, dynamic>?;
        if (pkgType != null) {
          packagings.add(
            PackagingItem(
              name:
                  pkgType['nameRu'] as String? ??
                  pkgType['name'] as String? ??
                  '',
              cost: _parseDouble(pkgType['baseCost']),
            ),
          );
        }
      }
    }

    if (packagings.isEmpty) {
      final packaging = json['packagingType'] as Map<String, dynamic>?;
      if (packaging != null) {
        packagings.add(
          PackagingItem(
            name:
                packaging['nameRu'] as String? ??
                packaging['name'] as String? ??
                '',
            cost: _parseDouble(packaging['baseCost']),
          ),
        );
      }
    }

    final rawPackagingUsage = json['packagingUsage'] ?? json['packagingUsages'];
    final packagingUsage = rawPackagingUsage is List
        ? rawPackagingUsage
              .whereType<Map>()
              .map(
                (row) => InvoicePackagingUsage.fromJson(
                  Map<String, dynamic>.from(row),
                ),
              )
              .where((row) => row.packagingTypeId > 0 && row.quantity > 0)
              .toList()
        : <InvoicePackagingUsage>[];

    final rawPackagingSurcharges = tariff?['packagingSurcharges'];
    final tariffPackagingSurcharges = rawPackagingSurcharges is List
        ? rawPackagingSurcharges
              .whereType<Map>()
              .map(
                (row) => InvoiceTariffPackagingSurcharge.fromJson(
                  Map<String, dynamic>.from(row),
                ),
              )
              .where((row) => row.packagingTypeId > 0 && row.amount > 0)
              .toList()
        : <InvoiceTariffPackagingSurcharge>[];

    int totalTracks = 0;
    final assemblyIds = <int>{};
    void addAssemblyId(Object? value) {
      final id = int.tryParse(value?.toString() ?? '');
      if (id != null && id > 0) assemblyIds.add(id);
    }

    addAssemblyId(json['assemblyId']);
    int tracksWithPhoto = 0;
    final invoiceBoxIds = <int>{};
    final fallbackBoxNumber = int.tryParse(invoiceNumber.split('-').last);
    void addInvoiceBoxId(dynamic value) {
      final id = int.tryParse(value?.toString() ?? '');
      if (id != null) invoiceBoxIds.add(id);
    }

    addInvoiceBoxId(json['boxId']);
    final rawBoxIds = json['boxIds'];
    if (rawBoxIds is List) {
      for (final id in rawBoxIds) {
        addInvoiceBoxId(id);
      }
    }

    final List<String> scalePhotoUrls = [];
    final List<Box> invoiceBoxes = [];
    final boxPackagingUsage = <InvoicePackagingUsage>[];
    final seenScalePhotoUrls = <String>{};

    void addScalePhoto(dynamic rawPhoto) {
      if (rawPhoto is! Map) return;
      final url = rawPhoto['url']?.toString();
      if (url == null || url.isEmpty || !seenScalePhotoUrls.add(url)) return;
      scalePhotoUrls.add(url);
    }

    void addScalePhotos(dynamic rawPhotos) {
      if (rawPhotos is! List) return;
      for (final photo in rawPhotos) {
        addScalePhoto(photo);
      }
    }

    addScalePhotos(json['scalePhotos']);

    void addBox(Map rawBox) {
      final box = Box.fromJson(Map<String, dynamic>.from(rawBox));
      invoiceBoxes.add(box);
      addScalePhotos(rawBox['scalePhotos']);
      if (rawBox['packagingUsages'] case final List rows) {
        for (final rawRow in rows.whereType<Map>()) {
          if (rawRow['clientUnitCost'] == null) continue;
          final row = InvoicePackagingUsage.fromJson({
            ...Map<String, dynamic>.from(rawRow),
            'boxId': box.id,
          });
          if (row.packagingTypeId > 0 && row.quantity > 0) {
            boxPackagingUsage.add(row);
          }
        }
      }
    }

    final linkedBoxes = json['linkedBoxes'];
    if (linkedBoxes is List) {
      for (final rawBox in linkedBoxes.whereType<Map>()) {
        if (int.tryParse(rawBox['id']?.toString() ?? '') == null) continue;
        addBox(rawBox);
        addAssemblyId(rawBox['assemblyId']);
      }
    }

    final assembly = json['assembly'] as Map<String, dynamic>?;
    if (assembly != null) {
      addAssemblyId(assembly['id']);
      addScalePhotos(assembly['scalePhotos']);

      final boxes = invoiceBoxes.isEmpty
          ? assembly['boxes'] as List? ?? []
          : const [];
      for (final rawBox in boxes) {
        if (rawBox is! Map) continue;
        final boxId = int.tryParse(rawBox['id']?.toString() ?? '');
        final boxNumber = int.tryParse(rawBox['number']?.toString() ?? '');
        final belongsToInvoice = invoiceBoxIds.isNotEmpty
            ? boxId != null && invoiceBoxIds.contains(boxId)
            : fallbackBoxNumber != null && boxNumber == fallbackBoxNumber;
        if (!belongsToInvoice) {
          continue;
        }
        addBox(rawBox);
      }

      final tracks = assembly['tracks'] as List? ?? [];
      totalTracks = tracks.length;
      for (final t in tracks) {
        final tm = t as Map<String, dynamic>;
        final pr = tm['photoRequests'] as List?;
        if (pr != null && pr.isNotEmpty) tracksWithPhoto++;
      }
    }

    final eventsList = json['events'] as List<dynamic>? ?? [];
    final statusHistory = eventsList
        .whereType<Map<String, dynamic>>()
        .where((event) => event['eventType']?.toString() == 'status_changed')
        .map(StatusTimelineEntry.fromEventJson)
        .toList();

    return InvoiceItem(
      id: json['id'].toString(),
      detailRequired: json['projection'] == 'client_list',
      isPost: json['serviceDirection'] == 'post',
      invoiceNumber: invoiceNumber,
      createdAt: createdAt,
      updatedAt: updatedAt,
      sendDate: sendDate,
      arrivalDate: arrivalDate,
      paidAt: paidAt,
      arrivalMarket: json['arrivalMarket'] as String?,
      arrivalMarketZh: json['arrivalMarketZh'] as String?,
      arrivalStatus: json['arrivalStatus'] as String?,
      status: status,
      statusName: statusName,
      statusColor: statusColor,
      tariffName: tariffName,
      tariffBaseCost: tariffBaseCost,
      tariffPricingType: tariff?['pricingType'] as String?,
      placesCount: json['placesCount'] as int? ?? 0,
      density: _parseDouble(json['density']),
      weight: _parseDouble(json['weight']),
      volume: _parseDouble(json['volume']),
      calculationMethod: json['calculationMethod'] as String?,
      transshipmentCost: _parseDouble(
        json['transshipmentCost'],
      ).let((v) => v > 0 ? v : null),
      insuranceCost: _parseDouble(
        json['insuranceCost'],
      ).let((v) => v > 0 ? v : null),
      insurancePercent: json['insurancePercent'] != null
          ? _parseDouble(json['insurancePercent']).let((v) => v > 0 ? v : null)
          : null,
      discountAmount: json['discount'] != null
          ? _parseDouble(json['discount']).let((v) => v > 0 ? v : null)
          : null,
      shippingCost: json['shippingCost'] != null
          ? _parseDouble(json['shippingCost']).let((v) => v > 0 ? v : null)
          : null,
      packagings: packagings,
      packagingUsage: packagingUsage,
      boxPackagingUsage: boxPackagingUsage,
      tariffPackagingSurcharges: tariffPackagingSurcharges,
      packagingCostTotal: _parseDouble(
        json['packagingCost'],
      ).let((v) => v > 0 ? v : null),
      totalCostUsd: _parseDouble(json['totalCostUSD']),
      totalCostCny: _parseDouble(json['totalCostCNY']),
      totalCostRub: _parseDouble(json['totalCostRUB']),
      clientRubRate: json['clientRubRate'] != null
          ? _parseDouble(json['clientRubRate']).let((v) => v > 0 ? v : null)
          : null,
      clientCnyRubRate: json['clientCnyRubRate'] != null
          ? _parseDouble(json['clientCnyRubRate']).let((v) => v > 0 ? v : null)
          : null,
      clientYuanRate: json['clientYuanRate'] != null
          ? _parseDouble(json['clientYuanRate']).let((v) => v > 0 ? v : null)
          : null,
      photoReportCostUsd: _parseDouble(json['photoReportCostUsd']),
      photoReportCharges: ((json['photoReportCharges'] as List?) ?? const [])
          .whereType<Map>()
          .map(
            (item) => InvoicePhotoReportCharge.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList(),
      photoReportPricingVersion: int.tryParse(
        '${json['photoReportPricingVersion']}',
      ),
      photoReportCoefficient: _parseDouble(
        json['photoReportCoefficient'],
      ).let((v) => v > 0 ? v : null),
      totalTracks: totalTracks,
      assemblyIds: Set.unmodifiable(assemblyIds),
      tracksWithPhoto: tracksWithPhoto,
      scalePhotoUrls: scalePhotoUrls,
      boxes: invoiceBoxes,
      clientCode: clientCode,
      bonusKgApplied: _parseDouble(json['bonusKgApplied']),
      clientPriceUnit: json['clientPriceUnit'] as String?,
      clientPriceManualOverride: json['clientPriceManualOverride'] == true,
      clientPricePerKg: json['clientPricePerKg'] != null
          ? _parseDouble(json['clientPricePerKg']).let((v) => v > 0 ? v : null)
          : null,
      clientPricePerKgWithPhoto: json['clientPricePerKgWithPhoto'] != null
          ? _parseDouble(
              json['clientPricePerKgWithPhoto'],
            ).let((v) => v > 0 ? v : null)
          : null,
      insurancePercentClient: json['insurancePercentClient'] != null
          ? _parseDouble(
              json['insurancePercentClient'],
            ).let((v) => v > 0 ? v : null)
          : null,
      insuranceCostClient: json['insuranceCostClient'] != null
          ? _parseDouble(
              json['insuranceCostClient'],
            ).let((v) => v > 0 ? v : null)
          : null,
      tkWaybillPhotoUrl: json['tkWaybillPhotoUrl'] as String?,
      bankQrPaymentAvailable: json['bankQrPaymentAvailable'] == true,
      bankQrPaymentUnavailableReason:
          json['bankQrPaymentUnavailableReason'] as String?,
      bankQrPaymentId: (json['bankQrPaymentId'] as num?)?.toInt(),
      paymentSummary: ClientPaymentSummary.tryParse(json['paymentSummary']),
      activeTopUp: ClientActiveTopUp.tryParse(json['activeTopUp']),
      paymentProvider: json['paymentProvider'] as String?,
      paymentMethod: json['paymentMethod'] as String?,
      paymentGift: InvoicePaymentGift.fromJson(json['paymentGift']),
      earlyPaymentBenefit: json['earlyPaymentBenefit'] is Map
          ? EarlyPaymentBenefit.fromJson(
              Map<String, dynamic>.from(json['earlyPaymentBenefit'] as Map),
            )
          : null,
      statusHistory: statusHistory,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

extension _DoubleLetExt on double {
  T let<T>(T Function(double) f) => f(this);
}

/// Доплата к цене доставки тарифа при наличии определённой упаковки.
class InvoiceTariffPackagingSurcharge {
  final int packagingTypeId;
  final String? packagingNameRu;
  final String? packagingNameZh;
  final double amount;
  final bool isActive;

  const InvoiceTariffPackagingSurcharge({
    required this.packagingTypeId,
    this.packagingNameRu,
    this.packagingNameZh,
    required this.amount,
    this.isActive = true,
  });

  factory InvoiceTariffPackagingSurcharge.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    double parseDouble(dynamic value) {
      if (value == null) return 0;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0;
      return 0;
    }

    final packagingType = json['packagingType'];
    final packagingTypeMap = packagingType is Map
        ? Map<String, dynamic>.from(packagingType)
        : null;
    return InvoiceTariffPackagingSurcharge(
      packagingTypeId: parseInt(json['packagingTypeId']),
      packagingNameRu:
          json['packagingNameRu'] as String? ??
          packagingTypeMap?['nameRu'] as String?,
      packagingNameZh:
          json['packagingNameZh'] as String? ??
          packagingTypeMap?['nameZh'] as String?,
      amount: parseDouble(json['amount']),
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  String displayName() {
    final name = packagingNameRu?.trim();
    return name == null || name.isEmpty ? 'Упаковка' : name;
  }
}

/// Элемент упаковки с названием и стоимостью
class PackagingItem {
  final String name;
  final double cost;

  const PackagingItem({required this.name, required this.cost});
}

/// Фактический расход упаковочных материалов в счёте.
class InvoicePackagingUsage {
  final String id;
  final int packagingTypeId;
  final int? boxId;
  final String name;
  final String? nameZh;
  final String kind;
  final String? source;
  final double quantity;
  final String unitLabel;
  final double clientUnitCost;
  final double clientTotalCost;

  const InvoicePackagingUsage({
    required this.id,
    required this.packagingTypeId,
    this.boxId,
    required this.name,
    this.nameZh,
    this.kind = 'primary',
    this.source,
    this.quantity = 0,
    this.unitLabel = 'шт.',
    this.clientUnitCost = 0,
    this.clientTotalCost = 0,
  });

  factory InvoicePackagingUsage.fromJson(Map<String, dynamic> json) {
    return InvoicePackagingUsage(
      id: json['id']?.toString() ?? '',
      packagingTypeId: _parseInt(json['packagingTypeId']),
      boxId: int.tryParse(json['boxId']?.toString() ?? ''),
      name:
          json['packagingNameRu'] as String? ??
          json['packagingName'] as String? ??
          'Упаковка',
      nameZh: json['packagingNameZh'] as String?,
      kind: json['kind']?.toString() ?? 'primary',
      source: json['source']?.toString(),
      quantity: _parseDouble(json['quantity']),
      unitLabel: json['unitLabel']?.toString() ?? 'шт.',
      clientUnitCost: _parseDouble(json['clientUnitCost']),
      clientTotalCost: _parseDouble(json['clientTotalCost']),
    );
  }

  bool get isPrimary => kind != 'addon';

  double get effectiveClientTotalCost {
    if (clientTotalCost > 0) return clientTotalCost;
    return clientUnitCost * quantity;
  }

  String displayName({required bool chinese}) =>
      chinese && nameZh?.trim().isNotEmpty == true ? nameZh! : name;

  String quantityDisplay({bool chinese = false}) {
    final value = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(2);
    final unit = switch ((chinese, unitLabel)) {
      (true, 'шт.') => '件',
      (true, 'м') => '米',
      _ => unitLabel,
    };
    return '$value $unit';
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}

class InvoicePhotoReportCharge {
  final int id;
  final int photoRequestId;
  final String trackNumber;
  final double amountUsd;
  const InvoicePhotoReportCharge({
    required this.id,
    required this.photoRequestId,
    required this.trackNumber,
    required this.amountUsd,
  });
  factory InvoicePhotoReportCharge.fromJson(Map<String, dynamic> json) =>
      InvoicePhotoReportCharge(
        id: int.tryParse('${json['id']}') ?? 0,
        photoRequestId: int.tryParse('${json['photoRequestId']}') ?? 0,
        trackNumber: json['trackNumber']?.toString() ?? '',
        amountUsd: double.tryParse('${json['amountUsd']}') ?? 0,
      );
}
