import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../application/garage_providers.dart';
import '../domain/garage_models.dart';
import 'garage_request_detail_screen.dart';
import 'garage_request_form_screen.dart';
import 'garage_ui.dart';
import 'garage_vehicle_form_screen.dart';

class GarageScreen extends ConsumerStatefulWidget {
  const GarageScreen({super.key});

  @override
  ConsumerState<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends ConsumerState<GarageScreen> {
  int _section = 0;

  Future<void> _refresh() async {
    ref.invalidate(garageAvailabilityProvider);
    ref.invalidate(garageVehiclesControllerProvider);
    ref.invalidate(garageRequestsProvider);
    await Future.wait([
      ref.read(garageAvailabilityProvider.future),
      ref.read(garageVehiclesControllerProvider.future),
      ref.read(garageRequestsProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final availability = ref.watch(garageAvailabilityProvider);
    final top = AppLayout.topBarTotalHeight(context);
    final bottom = AppLayout.bottomScrollPadding(context);

    Widget page(List<Widget> children) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, top * 0.7 + 16, 16, bottom + 22),
      children: [
        GaragePageHeader(
          title: tr(context, ru: 'Гараж', en: 'Garage', be: 'Гараж', zh: '停车场'),
          fallbackLocation: '/',
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );

    return availability.when(
      loading: () => page(const [
        AppSkeleton(kind: SkeletonKind.detail),
        SizedBox(height: 18),
        AppSkeleton(kind: SkeletonKind.row, count: 1, height: 44),
        SizedBox(height: 14),
        AppSkeleton(),
      ]),
      error: (error, _) => page([
        _AccessMessage(
          icon: Icons.cloud_off_rounded,
          title: tr(
            context,
            ru: 'Не удалось проверить доступ',
            en: 'Unable to check access',
            be: 'Немагчыма праверыць доступ',
            zh: '无法检查访问',
          ),
          subtitle: tr(
            context,
            ru: 'Потяните экран вниз или повторите позже.',
            en: 'Pull the screen down or repeat it later.',
            be: 'Пацягніце экран ўніз або паўтарыце пазней.',
            zh: '拉下屏幕或稍后再重复',
          ),
          onRetry: () => ref.invalidate(garageAvailabilityProvider),
        ),
      ]),
      data: (access) {
        if (!access.available) {
          return page([
            _AccessMessage(
              icon: Icons.garage_outlined,
              title: tr(
                context,
                ru: 'Гараж пока недоступен',
                en: 'The garage is not yet available',
                be: 'Гараж недаступны',
                zh: '车库尚没有车库',
              ),
              subtitle: _availabilityText(access.reason),
              onRetry: () => ref.invalidate(garageAvailabilityProvider),
            ),
          ]);
        }
        return AppRefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, top * 0.7 + 16, 16, bottom + 22),
            children: [
              GaragePageHeader(
                title: tr(
                  context,
                  ru: 'Гараж',
                  en: 'Garage',
                  be: 'Гараж',
                  zh: '停车场',
                ),
                fallbackLocation: '/',
              ),
              const SizedBox(height: 12),
              _buildHero(context),
              const SizedBox(height: 18),
              _buildSectionPicker(context),
              const SizedBox(height: 14),
              switch (_section) {
                0 => _VehiclesSection(ref: ref),
                _ => _RequestsSection(ref: ref),
              },
            ],
          ),
        );
      },
    );
  }

  Widget _buildHero(BuildContext context) {
    final vehicles =
        ref.watch(garageVehiclesControllerProvider).asData?.value.vehicles ??
        const <GarageVehicle>[];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: context.brandGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: context.brandPrimary.withValues(alpha: 0.20),
            blurRadius: 26,
            spreadRadius: -14,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              context,
              ru: 'Подбор запчастей',
              en: 'Spare parts selection',
              be: 'Падбор запчастак',
              zh: '备件选择',
            ),
            style: TextStyle(
              color: Colors.white,
              fontFamily: 'Gilroy',
              fontSize: 22,
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              ru: 'Добавьте автомобиль и отправьте список деталей — менеджер подберёт подходящие варианты.',
              en: 'Add a car and send a list of details -- the manager will pick up the right options.',
              be: 'Дадайце аўтамабіль і адпраўце спіс дэталяў — менеджэр падбярэ прыдатныя варыянты.',
              zh: '添加一辆车并发送一个详细信息列表 -- -- 经理将选择正确的选项。',
            ),
            style: TextStyle(
              color: context.appSurface(const Color(0xE6FFFFFF)),
              fontFamily: 'Gilroy',
              fontSize: 13.5,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 420;
              final buttons = [
                TrainingTarget(
                  id: 'garage.vehicle.create',
                  onActivate: () => showGarageVehicleFormModal(context),
                  child: _HeroAction(
                    icon: Icons.directions_car_filled_rounded,
                    label: tr(
                      context,
                      ru: 'Добавить авто',
                      en: 'Add Auto',
                      be: 'Дадаць аўто',
                      zh: '自动添加',
                    ),
                    onTap: () => showGarageVehicleFormModal(context),
                  ),
                ),
                TrainingTarget(
                  id: vehicles.isEmpty
                      ? 'garage.request.create.unavailable'
                      : 'garage.request.create',
                  child: _HeroAction(
                    icon: Icons.playlist_add_rounded,
                    label: tr(
                      context,
                      ru: 'Новая заявка',
                      en: 'New request',
                      be: 'Новая заяўка',
                      zh: '新请求',
                    ),
                    onTap: () {
                      if (vehicles.isEmpty) {
                        AppToast.show(
                          context,
                          'Сначала добавьте автомобиль',
                          icon: Icons.info_outline_rounded,
                        );
                        return;
                      }
                      _openRequestForm(context);
                    },
                  ),
                ),
              ];
              return compact
                  ? Column(
                      children: [
                        for (
                          var index = 0;
                          index < buttons.length;
                          index++
                        ) ...[
                          SizedBox(
                            width: double.infinity,
                            child: buttons[index],
                          ),
                          if (index == 0) const SizedBox(height: 6),
                        ],
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: buttons[0]),
                        const SizedBox(width: 10),
                        Expanded(child: buttons[1]),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openRequestForm(BuildContext context) async {
    final requestId = await showGarageRequestFormModal(context);
    if (!context.mounted || requestId == null) return;
    await showGarageRequestDetailModal(context, requestId: requestId);
  }

  Widget _buildSectionPicker(BuildContext context) {
    return GarageSegmentedControl(
      selectedIndex: _section,
      items: [
        (
          icon: Icons.directions_car_rounded,
          label: tr(
            context,
            ru: 'Автомобили',
            en: 'Vehicles',
            be: 'Аўтамабілі',
            zh: '车辆',
          ),
        ),
        (
          icon: Icons.assignment_rounded,
          label: tr(
            context,
            ru: 'Заявки',
            en: 'Requests',
            be: 'Заяўкі',
            zh: '请求',
          ),
        ),
      ],
      onChanged: (index) => setState(() => _section = index),
    );
  }
}

class _VehiclesSection extends StatelessWidget {
  final WidgetRef ref;

  const _VehiclesSection({required this.ref});

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(garageVehiclesControllerProvider);
    return state.when(
      loading: () => const AppSkeleton(),
      error: (error, _) => _InlineError(
        text: tr(
          context,
          ru: 'Не удалось загрузить автомобили',
          en: 'Unable to load vehicles',
          be: 'Немагчыма загрузіць аўтамабілі',
          zh: '无法装载车辆',
        ),
        onRetry: () => ref.invalidate(garageVehiclesControllerProvider),
      ),
      data: (data) {
        if (data.vehicles.isEmpty) {
          return GarageEmptyState(
            icon: Icons.directions_car_outlined,
            title: tr(
              context,
              ru: 'Автомобилей пока нет',
              en: 'No cars yet',
              be: 'Пакуль няма аўтамабіляў.',
              zh: '还没有汽车',
            ),
            subtitle: tr(
              context,
              ru: 'Добавьте VIN и основные данные автомобиля.',
              en: 'Add VIN and the main data of the car.',
              be: 'Дадайце VIN і асноўныя дадзеныя аўтамабіля.',
              zh: '添加VIN和汽车主数据',
            ),
            action: GarageSecondaryButton(
              label: tr(
                context,
                ru: 'Добавить автомобиль',
                en: 'Add Car',
                be: 'Дадаць аўтамабіль',
                zh: '添加驱动器',
              ),
              icon: Icons.add_rounded,
              onPressed: () => showGarageVehicleFormModal(context),
            ),
          );
        }
        return Column(
          children: [
            for (final vehicle in data.vehicles) ...[
              GarageCard(
                onTap: () =>
                    showGarageVehicleFormModal(context, vehicleId: vehicle.id),
                child: Row(
                  children: [
                    _RoundIcon(icon: Icons.directions_car_filled_rounded),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _vehicleTitle(vehicle),
                            style: TextStyle(
                              color: context.appInk,
                              fontFamily: 'Gilroy',
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _vehicleSubtitle(vehicle),
                            style: TextStyle(
                              color: context.appSecondaryInk,
                              fontFamily: 'Gilroy',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (vehicle.activeRequestCount > 0) ...[
                            const SizedBox(height: 7),
                            Text(
                              tr(
                                context,
                                ru: 'Активных заявок: ${vehicle.activeRequestCount}',
                                en: 'Active requests: ${vehicle.activeRequestCount}',
                                be: 'Актыўных заявак: ${vehicle.activeRequestCount}',
                                zh: '主动请求:${vehicle.activeRequestCount}',
                              ),
                              style: TextStyle(
                                color: context.brandInk,
                                fontFamily: 'Gilroy',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _RequestsSection extends StatelessWidget {
  final WidgetRef ref;

  const _RequestsSection({required this.ref});

  @override
  Widget build(BuildContext context) {
    final requests = ref.watch(garageRequestsProvider);
    final requestStatuses =
        ref.watch(garageRequestStatusesProvider).asData?.value ??
        const <GarageRequestStatusDefinition>[];
    return requests.when(
      loading: () => const AppSkeleton(),
      error: (error, _) => _InlineError(
        text: tr(
          context,
          ru: 'Не удалось загрузить заявки',
          en: 'Unable to download requests',
          be: 'Немагчыма загрузіць заяўкі',
          zh: '无法下载请求',
        ),
        onRetry: () => ref.invalidate(garageRequestsProvider),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return GarageEmptyState(
            icon: Icons.assignment_outlined,
            title: tr(
              context,
              ru: 'Заявок пока нет',
              en: 'No request yet',
              be: 'Заяўак пакуль няма',
              zh: '尚未提出要求',
            ),
            subtitle: tr(
              context,
              ru: 'Создайте заявку и добавьте несколько позиций.',
              en: 'Create an request and add several entries.',
              be: 'Стварыце заяўку і дадайце некалькі пазіцый.',
              zh: '创建请求并添加多个条目 。',
            ),
          );
        }
        return Column(
          children: [
            for (final request in rows) ...[
              Builder(
                builder: (context) {
                  final status = canonicalGarageRequestStatus(
                    request.status,
                    order: request.order,
                  );
                  final createdAt = request.createdAt;
                  return GarageCard(
                    onTap: () => showGarageRequestDetailModal(
                      context,
                      requestId: request.id,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RoundIcon(icon: Icons.receipt_long_rounded),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      request.requestNumber,
                                      style: TextStyle(
                                        color: context.appInk,
                                        fontFamily: 'Gilroy',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  GarageStatusChip(
                                    status: status,
                                    definition: garageRequestStatusDefinition(
                                      requestStatuses,
                                      status,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_partsCountLabel(request.items.length)}'
                                '${createdAt == null ? '' : ' · ${_dateLabel(createdAt)}'}',
                                style: TextStyle(
                                  color: context.appSecondaryInk,
                                  fontFamily: 'Gilroy',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _snapshotLabel(request.vehicleSnapshot),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appSecondaryInk,
                                  fontFamily: 'Gilroy',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _HeroAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeroAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appSurface(Colors.white),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: context.brandInk, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.brandInk,
                    fontFamily: 'Gilroy',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _vehicleTitle(GarageVehicle vehicle) {
  final nickname = vehicle.nickname?.trim() ?? '';
  if (nickname.isNotEmpty) return nickname;
  return [
    vehicle.make,
    vehicle.model,
    vehicle.modelYear.toString(),
  ].where((value) => value.trim().isNotEmpty).join(' ');
}

String _vehicleSubtitle(GarageVehicle vehicle) {
  final nickname = vehicle.nickname?.trim() ?? '';
  final vehicleName = [
    vehicle.make,
    vehicle.model,
    vehicle.modelYear.toString(),
  ].where((value) => value.trim().isNotEmpty).join(' ');
  if (nickname.isNotEmpty &&
      vehicleName.isNotEmpty &&
      nickname != vehicleName) {
    return '$vehicleName · VIN ${vehicle.vinNormalized}';
  }
  return 'VIN ${vehicle.vinNormalized}';
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;

  const _RoundIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: context.brandPrimary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, color: context.brandInk, size: 24),
    );
  }
}

class _InlineError extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _InlineError({required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return GarageEmptyState(
      icon: Icons.error_outline_rounded,
      title: text,
      subtitle: tr(
        context,
        ru: 'Проверьте соединение и повторите.',
        en: 'Check the connection and repeat it.',
        be: 'Праверце злучэнне і паўтарыце.',
        zh: '检查连接并重复 。',
      ),
      action: GarageSecondaryButton(
        label: tr(
          context,
          ru: 'Повторить',
          en: 'Retry',
          be: 'Паўтарыць',
          zh: '重试',
        ),
        icon: Icons.refresh_rounded,
        onPressed: onRetry,
      ),
    );
  }
}

class _AccessMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onRetry;

  const _AccessMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: GarageEmptyState(
            icon: icon,
            title: title,
            subtitle: subtitle,
            action: GarageSecondaryButton(
              label: tr(
                context,
                ru: 'Проверить снова',
                en: 'Check again',
                be: 'Праверыць зноў',
                zh: '再次检查',
              ),
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ),
        ),
      ),
    );
  }
}

String _snapshotLabel(Map<String, dynamic>? snapshot) {
  if (snapshot == null) return 'автомобиль';
  final make = snapshot['make']?.toString().trim() ?? '';
  final model = snapshot['model']?.toString().trim() ?? '';
  final year = snapshot['modelYear']?.toString().trim() ?? '';
  return [make, model, year].where((value) => value.isNotEmpty).join(' ');
}

String _partsCountLabel(int count) {
  final mod10 = count % 10;
  final mod100 = count % 100;
  final suffix = mod10 == 1 && mod100 != 11
      ? 'запчасть'
      : mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)
      ? 'запчасти'
      : 'запчастей';
  return '$count $suffix';
}

String _dateLabel(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year}';
}

String _availabilityText(String? reason) {
  return switch (reason) {
    'client_disabled' => 'Агент ещё не включил Гараж для вашего аккаунта.',
    'agent_disabled' ||
    'feature_disabled' => 'Сервис временно выключен вашим агентом.',
    _ => 'Сервис пока недоступен. Попробуйте позднее.',
  };
}
