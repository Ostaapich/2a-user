import '../../post/presentation/post_widgets.dart';
import '../../training/presentation/training_target.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/modal_route_owner.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:excel/excel.dart' as xls;
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/utils/company_link_launcher.dart';
import '../../../core/utils/file_download_helper.dart';

import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../auth/data/auth_provider.dart';
import '../../auth/data/passkey_auth_service.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../tracks/data/tracks_provider.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../korobysh/client_achievements.dart';
import '../../korobysh/warehouse_entry.dart';
import '../../loyalty/presentation/client_loyalty_section.dart';
import '../../loyalty/data/client_loyalty_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../data/invoice_export_data.dart';
import '../data/track_export_data.dart';
import '../data/xlsx_image_embedder.dart';
import '../data/profile_provider.dart';
import 'cargo_profile_ui.dart';
import 'profile_interface_style_selector.dart';
import 'profile_language_selector.dart';
import 'profile_theme_selector.dart';
import 'profile_terminal_selector.dart';
import 'verified_phone_change_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_input_safety.dart';
import '../../auth/data/auth_form_exit_guards.dart';

void _showStyledSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) => AppToast.showCargo(context, message, isError: isError);

class _ProfileIdentity extends ConsumerWidget {
  const _ProfileIdentity(this.profile);
  final ClientProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final clientCode = design.bubble
        ? ref.watch(activeClientCodeProvider)?.trim()
        : null;
    final status = profile.isActive
        ? (
            tr(context, ru: 'Активен', zh: '正常'),
            design.dark ? const Color(0xFF91D2AF) : const Color(0xFF206148),
          )
        : (tr(context, ru: 'Неактивен', zh: '未激活'), design.secondary);
    final details = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          profile.fullName.isEmpty
              ? tr(context, ru: 'Личный кабинет', zh: '个人账户')
              : profile.fullName,
          style: design.text(22, FontWeight.w800, lineHeight: 27),
        ),
        Row(
          spacing: 6,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: status.$2,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 7),
            ),
            Flexible(
              child: Text(
                status.$1,
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: status.$2,
                  lineHeight: 17,
                ),
              ),
            ),
          ],
        ),
      ],
    );
    return CargoProfileCard(
      bubbleRadius: 23.66,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 91),
          child: clientCode == null || clientCode.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: details,
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(15, 7, 9, 7),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stack =
                          constraints.maxWidth < 280 ||
                          MediaQuery.textScalerOf(context).scale(22) > 30;
                      final badge = _ProfileCodeBadge(
                        code: clientCode,
                        width: stack ? constraints.maxWidth : 130,
                      );
                      if (stack) {
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [details, badge],
                        );
                      }
                      return Row(
                        spacing: 12,
                        children: [
                          Expanded(child: details),
                          badge,
                        ],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _ProfileCodeBadge extends StatelessWidget {
  const _ProfileCodeBadge({required this.code, required this.width});

  final String code;
  final double width;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 75),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: design.accent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 1,
        children: [
          Text(
            tr(context, ru: 'Код клиента', zh: '客户代码'),
            style: design.text(12, FontWeight.w700, color: design.onAccent),
          ),
          Text(
            code,
            style: design.text(
              20,
              FontWeight.w800,
              color: design.onAccent,
              lineHeight: 25,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileIdentitySkeleton extends StatelessWidget {
  const _ProfileIdentitySkeleton();

  @override
  Widget build(BuildContext context) {
    final color = CargoDesign(context).muted;
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: 56,
            child: Row(
              spacing: 13,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      for (final width in [142.0, 84.0])
                        Container(
                          width: width,
                          height: 12,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  // Export button keys for sharePositionOrigin on iPad
  final ScrollController _scrollController = ScrollController();
  late final _packageInfo = PackageInfo.fromPlatform();
  final _invoicesExportButtonKey = GlobalKey();
  final _tracksExportButtonKey = GlobalKey();

  // Editing state
  late final AuthFormExitGuards _exitGuards;
  bool _confirmingExit = false;
  bool _isEditing = false;
  String _originalName = '', _originalEmail = '';
  DateTime? _originalUpdatedAt;
  late ClientProfile _editingProfile;
  late TerminalSelection _selectedTerminal;
  final _terminalSelectorKey = GlobalKey();
  final _saveErrorKey = GlobalKey();
  int? _unavailableMarketId;
  bool get _hasUnsavedChanges =>
      (_isEditing &&
          (_fullNameController.text != _originalName ||
              _emailController.text != _originalEmail ||
              _selectedTerminal != savedTerminal(_editingProfile))) ||
      (_isChangingPassword &&
          [
            _currentPasswordController,
            _newPasswordController,
            _confirmPasswordController,
          ].any((c) => c.text.isNotEmpty));
  bool _isSaving = false;
  String? _nameError, _emailError, _profileSaveError, _verifiedPhone;
  String? _passwordError;
  var _profileRoutes = ModalRouteOwner();
  final _sheetUpdates = ValueNotifier<int>(0);
  bool _isExportingTracks = false;
  int _trackExportProcessed = 0;
  int _trackExportTotal = 0;
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();

  // Password change state
  bool _isChangingPassword = false;
  bool _isSavingPassword = false;
  bool _isLoadingPasskeyStatus = true;
  bool _isLoadingPasskeyAvailability = true;
  bool _isBindingPasskey = false;
  bool _isUnlinkingPasskey = false;
  bool _passkeyAvailable = false;
  PasskeyStatus? _passkeyStatus;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _exitGuards = ref.read(authFormExitGuardsProvider)
      ..profile = _confirmProfileExit;
    for (final c in [
      _fullNameController,
      _emailController,
      _currentPasswordController,
      _newPasswordController,
      _confirmPasswordController,
    ]) {
      c.addListener(_refreshDraftState);
    }
  }

  @override
  void dispose() {
    if (_exitGuards.profile == _confirmProfileExit) _exitGuards.profile = null;
    _profileRoutes.dispose();
    _sheetUpdates.dispose();
    _scrollController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final profileAsync = ref.watch(clientProfileProvider);
    final profile = profileAsync.isReloading || profileAsync.hasError
        ? null
        : profileAsync.value;
    ref.listen(clientProfileProvider, _syncEditingProfile);
    void retry() => ref.invalidate(clientProfileProvider);

    return Stack(
      children: [
        AppRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(clientProfileProvider);
            ref.invalidate(clientLoyaltyProvider);
            try {
              await ref.read(clientProfileProvider.future);
            } catch (_) {
              // The profile's error state supplies the retry action.
            }
          },
          isRefreshSuccessful: () =>
              ref.read(clientProfileProvider).value != null,
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: cargoProfilePagePadding(context),
            children: [
              const PostPassportEntry(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 17,
                children: [
                  CargoProfileHeader(
                    rasterizeIcon: true,
                    title: tr(context, ru: 'Профиль', zh: '个人资料'),
                    onBack: _leaveProfile,
                  ),
                  const CargoProfileCard(children: [ProfileLanguageSelector()]),
                  if (profile != null) ...[
                    _ProfileIdentity(profile),
                    _buildPersonalDataSection(profile),
                    CargoProfileSection(
                      title: tr(context, ru: 'Настройки', zh: '设置'),
                      child: CargoProfileCard(
                        children: [
                          CargoProfileRow(
                            rasterizeIcons: true,
                            icon: 'profileBell',
                            title: tr(context, ru: 'Уведомления', zh: '通知'),
                            subtitle: tr(
                              context,
                              ru: 'События и разрешения',
                              zh: '事件与权限',
                            ),
                            onTap: () => context.push('/profile/notifications'),
                          ),
                          const CargoProfileDivider(),
                          CargoProfileRow(
                            rasterizeIcons: true,
                            icon: 'profileLock',
                            title: tr(context, ru: 'Безопасность', zh: '账户安全'),
                            subtitle: tr(
                              context,
                              ru: 'Пароль и быстрый вход',
                              zh: '密码和快捷登录',
                            ),
                            onTap: _openSecurity,
                          ),
                          const CargoProfileDivider(),
                          const ProfileThemeSelector(),
                          const CargoProfileDivider(),
                          const ProfileInterfaceStyleSelector(),
                        ],
                      ),
                    ),
                    if (ref.watch(clientLoyaltyProvider).value
                        case final loyalty?)
                      CargoProfileCard(
                        bubbleRadius: 29,
                        bubbleRaised: false,
                        children: [
                          CargoProfileRow(
                            icon: 'profileGift',
                            title: tr(
                              context,
                              ru: 'Бонусы и уровень',
                              zh: '积分与会员等级',
                            ),
                            subtitle: tr(
                              context,
                              ru: '${loyaltyTierLabel(context, loyalty.tier)} · ${loyalty.balance} бонусов',
                              en: '${loyaltyTierLabel(context, loyalty.tier)} · ${loyalty.balance} bonus',
                              be: '${loyaltyTierLabel(context, loyalty.tier)} · ${loyalty.balance} бонусаў',
                              zh: '${loyaltyTierLabel(context, loyalty.tier)} · ${loyalty.balance} 积分',
                            ),
                            onTap: () => context.push('/profile/loyalty'),
                          ),
                        ],
                      ),
                    CargoProfileCard(
                      bubbleRadius: 29,
                      bubbleRaised: false,
                      children: [
                        CargoProfileRow(
                          icon: 'profileBox',
                          title: tr(context, ru: 'Мой склад', zh: '我的仓库'),
                          subtitle: tr(
                            context,
                            ru: 'Коробыш, посылки и достижения',
                            zh: '小龙、包裹和成就',
                          ),
                          onTap: () => context.push(WarehouseEntry.path),
                        ),
                      ],
                    ),
                    if (const bool.fromEnvironment('KOROBYSH_ACHIEVEMENTS'))
                      CargoProfileCard(
                        bubbleRadius: 29,
                        bubbleRaised: false,
                        children: [
                          CargoProfileRow(
                            icon: 'profileBox',
                            title: tr(context, ru: 'Достижения', zh: '成就'),
                            subtitle: tr(
                              context,
                              ru: 'Треки, фотоотчёты и отправки',
                              zh: '包裹、拍照申请与发货',
                            ),
                            onTap: () => _showProfileForm(
                              (_) => const ClientAchievementsSheet(),
                            ),
                          ),
                        ],
                      ),
                    if (profile.agent != null) _buildCompanySection(profile),
                    CargoProfileSection(
                      title: tr(context, ru: 'Выгрузка данных', zh: '导出数据'),
                      child: CargoProfileCard(
                        children: [
                          CargoProfileRow(
                            rasterizeIcons: true,
                            key: _invoicesExportButtonKey,
                            icon: 'profileFile',
                            title: tr(
                              context,
                              ru: 'Выгрузить счета в Excel',
                              zh: '将账单导出到 Excel',
                            ),
                            onTap: () =>
                                _exportInvoices(_invoicesExportButtonKey),
                          ),
                          const CargoProfileDivider(),
                          CargoProfileRow(
                            rasterizeIcons: true,
                            key: _tracksExportButtonKey,
                            icon: 'profileDelivery',
                            title: tr(
                              context,
                              ru: 'Выгрузить треки в Excel',
                              zh: '将运单导出到 Excel',
                            ),
                            onTap: _isExportingTracks
                                ? null
                                : () => _exportTracks(_tracksExportButtonKey),
                          ),
                        ],
                      ),
                    ),
                    CargoProfileCard(
                      bubbleRadius: 27,
                      bubbleRaised: false,
                      children: [
                        CargoProfileRow(
                          rasterizeIcons: true,
                          icon: 'profileExit',
                          title: tr(
                            context,
                            ru: 'Выйти из аккаунта',
                            zh: '退出账号',
                          ),
                          danger: true,
                          onTap: _logout,
                        ),
                      ],
                    ),
                    FutureBuilder<PackageInfo>(
                      future: _packageInfo,
                      builder: (context, snapshot) {
                        final info = snapshot.data;
                        return info == null
                            ? const SizedBox.shrink()
                            : Text(
                                tr(
                                  context,
                                  ru: 'Версия ${info.version} (${info.buildNumber})',
                                  en: 'Version ${info.version} (${info.buildNumber})',
                                  be: 'Версія ${info.version} (${info.buildNumber})',
                                  zh: '版本 ${info.version} (${info.buildNumber})',
                                ),
                                textAlign: TextAlign.center,
                                style: design.text(
                                  13,
                                  FontWeight.w600,
                                  color: design.secondary,
                                  lineHeight: 18,
                                ),
                              );
                      },
                    ),
                  ] else if (profileAsync.isLoading &&
                      !profileAsync.hasError) ...[
                    const _ProfileIdentitySkeleton(),
                    const CargoProfileSkeleton([181, 130, 213, 160]),
                  ] else
                    CargoProfileRetryCard(
                      title: tr(
                        context,
                        ru: 'Не удалось загрузить профиль',
                        zh: '无法加载个人资料',
                      ),
                      message: tr(
                        context,
                        ru: 'Проверьте подключение к интернету и попробуйте ещё раз.',
                        zh: '请检查网络连接并重试。',
                      ),
                      onRetry: retry,
                    ),
                ],
              ),
            ],
          ),
        ),
        ScrollToTopButton(controller: _scrollController),
        if (_isExportingTracks)
          Positioned.fill(
            child: _TrackExportProgressOverlay(
              processed: _trackExportProcessed,
              total: _trackExportTotal,
            ),
          ),
      ],
    );
  }

  void _updateProfile(VoidCallback update) {
    setState(update);
    _sheetUpdates.value++;
  }

  void _refreshDraftState() {
    if (mounted) _updateProfile(() {});
  }

  Future<bool> _confirmProfileExit() async {
    if (_isSaving || _isSavingPassword || _confirmingExit) return false;
    if (!_hasUnsavedChanges) return true;
    _confirmingExit = true;
    try {
      return await _confirmDiscard();
    } finally {
      _confirmingExit = false;
    }
  }

  void _leaveProfile() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<bool> _confirmDiscard() => confirmCargoProfileAction(
    context,
    title: tr(context, ru: 'Отменить изменения?', zh: '放弃更改？'),
    message: _isChangingPassword
        ? tr(context, ru: 'Изменения пароля ещё не сохранены.', zh: '密码更改尚未保存。')
        : tr(
            context,
            ru: 'Изменения в личных данных ещё не сохранены.',
            zh: '个人资料的更改尚未保存。',
          ),
    action: tr(context, ru: 'Отменить изменения', zh: '放弃更改'),
    cancelLabel: tr(context, ru: 'Остаться', zh: '继续编辑'),
    icon: 'profileEdit',
  );

  Future<void> _cancelForm(BuildContext sheetContext) async {
    if (await _confirmProfileExit() &&
        sheetContext.mounted &&
        ModalRoute.of(sheetContext)?.isCurrent == true) {
      Navigator.of(sheetContext).pop();
    }
  }

  Future<void> _changePhone() async {
    final changed = await showCargoProfileSheet<String>(
      context,
      (_) => const VerifiedPhoneChangeSheet(),
    );
    if (!mounted || changed == null) return;
    _updateProfile(() => _verifiedPhone = changed);
    ref.invalidate(clientProfileProvider);
    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: 'Номер телефона подтверждён и обновлён',
        zh: '电话号码已验证并更新',
      ),
    );
  }

  Future<void> _showProfileForm(WidgetBuilder builder) =>
      showCargoProfileSheet<void>(context, _profileRoutes.bind(builder));

  void _syncEditingProfile(
    AsyncValue<ClientProfile?>? previous,
    AsyncValue<ClientProfile?> next,
  ) {
    if (!_isEditing) return;
    // Riverpod may retain the previous value while the next account loads.
    if (next.isReloading ||
        (next.hasValue && next.value?.id != _editingProfile.id)) {
      _profileRoutes.dispose();
      _profileRoutes = ModalRouteOwner();
      return;
    }
    final profile = next.asData?.value;
    if (profile == null) return;
    _updateProfile(() {
      final unchanged = _selectedTerminal == savedTerminal(_editingProfile);
      final changedMode =
          (profile.terminalMarkets == null) !=
          (_editingProfile.terminalMarkets == null);
      if (unchanged || changedMode) {
        _selectedTerminal = savedTerminal(profile);
      } else if (_selectedTerminal.marketId case final id?
          when !profile.terminalMarkets!.any((row) => row.id == id)) {
        _unavailableMarketId = id;
        _selectedTerminal = savedTerminal(profile);
      }
      _editingProfile = profile;
    });
  }

  bool get _editingCurrentClient {
    final profile = ref.read(clientProfileProvider);
    return _isEditing &&
        !profile.isReloading &&
        profile.value?.id == _editingProfile.id;
  }

  Future<void> _startEditing(ClientProfile profile) async {
    if (_isEditing) return;
    _updateProfile(() {
      _isEditing = true;
      _nameError = _emailError = _profileSaveError = null;
      _originalName = _fullNameController.text = profile.fullName;
      _originalEmail = _emailController.text = profile.email;
      // Terminal refreshes update the directory, not this draft's version.
      _originalUpdatedAt = profile.updatedAt;
      _editingProfile = profile;
      _selectedTerminal = savedTerminal(profile);
      _unavailableMarketId = null;
      _verifiedPhone = profile.phone;
    });
    await _showProfileForm(
      (sheetContext) => ListenableBuilder(
        listenable: _sheetUpdates,
        builder: (context, _) => PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_cancelForm(sheetContext));
          },
          child: CargoProfileSheet(
            title: tr(context, ru: 'Личные данные', zh: '个人资料'),
            footer: CargoProfileActions(
              label: _isSaving
                  ? tr(context, ru: 'Сохраняем…', zh: '保存中…')
                  : tr(context, ru: 'Сохранить', zh: '保存'),
              onCancel: _isSaving ? null : () => _cancelForm(sheetContext),
              onSubmit: _isSaving
                  ? null
                  : () async {
                      if (await _saveProfile() && sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _buildProfileField(
                  context,
                  controller: _fullNameController,
                  label: tr(context, ru: 'ФИО', zh: '姓名'),
                  error: _nameError,
                  onChanged: (_) => _updateProfile(() => _nameError = null),
                ),
                _buildProfileField(
                  context,
                  controller: _emailController,
                  label: tr(context, ru: 'Почта', zh: '邮箱'),
                  error: _emailError,
                  onChanged: (_) => _updateProfile(() => _emailError = null),
                  keyboardType: TextInputType.emailAddress,
                ),
                CargoProfileCard(
                  children: [
                    CargoProfileRow(
                      icon: 'profilePhone',
                      title: tr(
                        context,
                        ru: 'Телефон для восстановления',
                        zh: '账户恢复电话',
                      ),
                      subtitle: _verifiedPhone ?? '—',
                      onTap: _isSaving ? null : _changePhone,
                    ),
                  ],
                ),
                Text(
                  tr(
                    context,
                    ru: 'Новый номер подтверждается звонком.',
                    zh: '新号码通过电话验证。',
                  ),
                  style: CargoDesign(context).text(
                    13,
                    FontWeight.w600,
                    color: CargoDesign(context).secondary,
                    lineHeight: 18,
                  ),
                ),
                ProfileTerminalSelector(
                  key: _terminalSelectorKey,
                  profile: _editingProfile,
                  selected: _selectedTerminal,
                  unavailableId: _unavailableMarketId,
                  onChanged: _isSaving
                      ? null
                      : (choice) => _updateProfile(() {
                          _selectedTerminal = choice;
                          _profileSaveError = null;
                        }),
                ),
                if (_profileSaveError case final message?)
                  CargoProfileNotice(key: _saveErrorKey, title: message),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) _updateProfile(() => _isEditing = false);
  }

  Future<bool> _saveProfile() async {
    if (_isSaving || !_editingCurrentClient) return false;
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    _updateProfile(() {
      _nameError = fullName.length < 2
          ? tr(context, ru: 'Введите ФИО', zh: '请输入姓名')
          : null;
      _emailError = isValidAuthEmail(email)
          ? null
          : tr(
              context,
              ru: 'Укажите адрес в формате имя@домен.',
              zh: '请输入姓名@域名格式的邮箱。',
            );
      _profileSaveError = null;
    });
    if (_nameError != null || _emailError != null) return false;
    final nameChanged = fullName != _originalName.trim();
    final emailChanged = email != _originalEmail.trim();
    final changed = _selectedTerminal != savedTerminal(_editingProfile);
    if (!nameChanged && !emailChanged && !changed) return true;
    _updateProfile(() => _isSaving = true);
    final directory = _editingProfile.terminalMarkets != null;
    final marketId = _selectedTerminal.marketId;
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateProfile(
            expectedUpdatedAt: _originalUpdatedAt,
            fullName: nameChanged ? fullName : null,
            email: emailChanged ? email : null,
            terminal: changed && !directory ? _selectedTerminal.legacy : null,
            clearTerminal:
                changed && !directory && _selectedTerminal.legacy == null,
            terminalMarketId: changed && directory ? marketId : null,
            clearTerminalMarket: changed && directory && marketId == null,
          );
      if (!mounted || !_editingCurrentClient) return false;
      ref.invalidate(clientProfileProvider);
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Профиль обновлён', zh: '个人资料已保存'),
      );
      return true;
    } catch (error) {
      if (!mounted || !_editingCurrentClient) return false;
      final response = error is DioException ? error.response : null;
      final body = response?.data;
      if (response?.statusCode == 409 &&
          body is Map &&
          body['code'] == 'CLIENT_PROFILE_CHANGED') {
        FocusManager.instance.primaryFocus?.unfocus();
        _updateProfile(() {
          _profileSaveError = tr(
            context,
            ru: 'Профиль изменился. Ваши правки не сохранены. Откройте форму заново и проверьте данные.',
            zh: '个人资料已更新。本次更改未保存，请重新打开编辑窗口并核对资料。',
          );
        });
        ref.invalidate(clientProfileProvider);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final notice = _saveErrorKey.currentContext;
          if (mounted && notice != null && notice.mounted) {
            unawaited(Scrollable.ensureVisible(notice));
          }
        });
      } else if (marketId != null &&
          changed &&
          response?.statusCode == 409 &&
          body is Map &&
          body['code'] == 'MARKET_UNAVAILABLE') {
        await _reloadTerminals(marketId);
      } else {
        _updateProfile(
          () => _profileSaveError = ErrorUtils.getErrorInfo(
            error,
          ).getMessage(context),
        );
      }
      return false;
    } finally {
      if (mounted) _updateProfile(() => _isSaving = false);
    }
  }

  Future<void> _openCompanyLink(
    Uri uri, {
    CompanyLinkDestination? destination,
  }) async {
    try {
      final opened = await launchCompanyLink(
        uri,
        source: CompanyLinkSource.profile,
        destination: destination,
      );
      if (!mounted) return;
      if (!opened) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Не удалось открыть ссылку',
            en: 'Unable to open link',
            be: 'Немагчыма адкрыць спасылку',
            zh: '无法打开链接',
          ),
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Не удалось открыть ссылку',
          en: 'Unable to open link',
          be: 'Немагчыма адкрыць спасылку',
          zh: '无法打开链接',
        ),
        isError: true,
      );
    }
  }

  Uri _webUri(String value) {
    final trimmed = value.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.parse(trimmed);
    }
    return Uri.parse('https://$trimmed');
  }

  String? _textOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Uri _messengerUri(String value, {bool isTelegram = false}) {
    final trimmed = value.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.parse(trimmed);
    }
    if (isTelegram && !trimmed.contains('/') && !trimmed.contains('.')) {
      final username = trimmed.replaceFirst('@', '');
      return Uri.parse('https://t.me/$username');
    }
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.isNotEmpty && digits.length >= 7) {
      return Uri.parse('https://wa.me/$digits');
    }
    return _webUri(trimmed);
  }

  Future<void> _reloadTerminals(int unavailableId) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _updateProfile(() {
      _unavailableMarketId = unavailableId;
      _selectedTerminal = savedTerminal(_editingProfile);
    });
    try {
      ref.invalidate(clientProfileProvider);
      await ref.read(clientProfileProvider.future);
    } catch (error) {
      if (!mounted || !_isEditing) return;
      _updateProfile(
        () => _profileSaveError = ErrorUtils.getErrorInfo(
          error,
        ).getMessage(context),
      );
    }
    if (!mounted || !_isEditing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selector = _terminalSelectorKey.currentContext;
      if (mounted && selector != null && selector.mounted) {
        unawaited(Scrollable.ensureVisible(selector));
      }
    });
  }

  Widget _buildPersonalDataSection(ClientProfile profile) {
    final design = CargoDesign(context);
    return CargoProfileCard(
      hasEdgeCutouts: true,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: Row(
              spacing: 9,
              children: [
                Expanded(
                  child: Text(
                    tr(context, ru: 'Личные данные', zh: '个人资料'),
                    style: design.text(18, FontWeight.w800, lineHeight: 23),
                  ),
                ),
                TrainingTarget(
                  id: 'profile.edit',
                  child: OutlinedButton.icon(
                    style: design.outline(radius: 10, height: 42),
                    onPressed: () => _startEditing(profile),
                    icon: CargoIcon(
                      'profileEdit',
                      width: 17,
                      color: design.ink,
                    ),
                    label: Text(tr(context, ru: 'Изменить', zh: '编辑')),
                  ),
                ),
              ],
            ),
          ),
        ),
        CargoPerforation(
          background: design.surface,
          height: 12,
          lineInset: 16,
          strokeWidth: 1,
        ),
        CargoProfileDatum(tr(context, ru: 'ФИО', zh: '姓名'), profile.fullName),
        const CargoProfileDivider(),
        CargoProfileDatum(
          tr(context, ru: 'Телефон', zh: '电话'),
          profile.phone ?? '—',
        ),
        const CargoProfileDivider(),
        CargoProfileDatum(tr(context, ru: 'Почта', zh: '邮箱'), profile.email),
        const CargoProfileDivider(),
        CargoProfileDatum(
          tr(context, ru: 'Терминал получения', zh: '提货站'),
          profileTerminalLabel(context, profile),
        ),
      ],
    );
  }

  Widget _buildProfileField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    String? error,
    ValueChanged<String>? onChanged,
    TextInputType? keyboardType,
    String? hint,
    bool obscure = false,
    VoidCallback? onToggle,
    TextInputAction action = TextInputAction.next,
  }) {
    final design = CargoDesign(context);
    final outline = error != null ? cargoProfileDanger(context) : design.border;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            textInputAction: action,
            onChanged: onChanged,
            obscureText: obscure,
            enabled: !_isSaving && !_isSavingPassword,
            autocorrect: onToggle == null,
            enableSuggestions: onToggle == null,
            style: design.text(15, FontWeight.w600, lineHeight: 20),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: design.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 13,
              ),
              enabledBorder: appInputBorder(outline, radius: 11),
              disabledBorder: appInputBorder(outline, radius: 11),
              focusedBorder: appInputBorder(
                error == null ? design.accent : outline,
                radius: 11,
              ),
              suffixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              suffixIcon: onToggle == null
                  ? null
                  : IconButton(
                      tooltip: obscure
                          ? tr(context, ru: 'Показать пароль', zh: '显示密码')
                          : tr(context, ru: 'Скрыть пароль', zh: '隐藏密码'),
                      onPressed: onToggle,
                      icon: obscure
                          ? CargoIcon(
                              'profileEye',
                              width: 19,
                              color: design.secondary,
                            )
                          : Icon(
                              Icons.visibility_off_outlined,
                              size: 19,
                              color: design.secondary,
                            ),
                    ),
            ),
          ),
        ),
        if ((error ?? hint) case final message?)
          Text(
            message,
            style: design.text(
              13,
              FontWeight.w600,
              color: error == null
                  ? design.secondary
                  : cargoProfileDanger(context),
              lineHeight: 17,
            ),
          ),
      ],
    );
  }

  Future<void> _openSecurity() {
    _updateProfile(() => _isLoadingPasskeyAvailability = true);
    unawaited(_loadPasskeyState());
    return _showProfileForm(
      (_) => ListenableBuilder(
        listenable: _sheetUpdates,
        builder: (context, _) {
          final loading =
              _isLoadingPasskeyAvailability || _isLoadingPasskeyStatus;
          final hasPasskey =
              _passkeyAvailable && _passkeyStatus?.enabled == true;
          final busy = _isBindingPasskey || _isUnlinkingPasskey;
          return CargoProfileSheet(
            title: tr(context, ru: 'Безопасность', zh: '账户安全'),
            child: CargoProfileCard(
              children: [
                CargoProfileRow(
                  icon: 'profileLock',
                  title: tr(context, ru: 'Сменить пароль', zh: '更改密码'),
                  onTap: _openPassword,
                ),
                const CargoProfileDivider(),
                CargoProfileRow(
                  icon: 'profileFingerprint',
                  title: loading
                      ? tr(
                          context,
                          ru: 'Проверяем быстрый вход…',
                          zh: '正在检查快捷登录…',
                        )
                      : hasPasskey
                      ? tr(context, ru: 'Быстрый вход подключён', zh: '已连接快捷登录')
                      : _passkeyAvailable
                      ? tr(context, ru: 'Привязать быстрый вход', zh: '连接快捷登录')
                      : tr(context, ru: 'Быстрый вход', zh: '快捷登录'),
                  subtitle: loading
                      ? null
                      : _passkeyAvailable
                      ? tr(
                          context,
                          ru: 'Face ID или отпечаток пальца',
                          zh: 'Face ID 或指纹',
                        )
                      : tr(
                          context,
                          ru: 'Face ID или отпечаток пальца недоступны. Проверьте настройки устройства.',
                          zh: 'Face ID 或指纹不可用。请检查设备设置。',
                        ),
                  onTap: loading || busy || hasPasskey || !_passkeyAvailable
                      ? null
                      : _bindPasskey,
                ),
                if (hasPasskey && !loading) ...[
                  const CargoProfileDivider(),
                  CargoProfileRow(
                    icon: 'profileKey',
                    title: tr(
                      context,
                      ru: 'Отвязать быстрый вход',
                      zh: '取消快捷登录',
                    ),
                    danger: true,
                    onTap: busy ? null : _confirmAndUnlinkPasskey,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPassword() async {
    if (_isChangingPassword) return;
    _updateProfile(() {
      _isChangingPassword = true;
      _passwordError = null;
      _obscureCurrentPassword = _obscureNewPassword = _obscureConfirmPassword =
          true;
    });
    await _showProfileForm(
      (sheetContext) => ListenableBuilder(
        listenable: _sheetUpdates,
        builder: (context, _) => PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_cancelForm(sheetContext));
          },
          child: CargoProfileSheet(
            title: tr(context, ru: 'Сменить пароль', zh: '更改密码'),
            footer: CargoProfileActions(
              label: _isSavingPassword
                  ? tr(context, ru: 'Сохраняем…', zh: '保存中…')
                  : tr(context, ru: 'Сменить пароль', zh: '更改密码'),
              onCancel: _isSavingPassword
                  ? null
                  : () => _cancelForm(sheetContext),
              onSubmit: _isSavingPassword
                  ? null
                  : () async {
                      if (await _savePassword() && sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _buildProfileField(
                  context,
                  controller: _currentPasswordController,
                  label: tr(context, ru: 'Текущий пароль', zh: '当前密码'),
                  obscure: _obscureCurrentPassword,
                  onToggle: () => _updateProfile(
                    () => _obscureCurrentPassword = !_obscureCurrentPassword,
                  ),
                ),
                _buildProfileField(
                  context,
                  controller: _newPasswordController,
                  label: tr(context, ru: 'Новый пароль', zh: '新密码'),
                  hint: tr(context, ru: 'Минимум 6 символов.', zh: '至少 6 个字符。'),
                  obscure: _obscureNewPassword,
                  onToggle: () => _updateProfile(
                    () => _obscureNewPassword = !_obscureNewPassword,
                  ),
                ),
                _buildProfileField(
                  context,
                  controller: _confirmPasswordController,
                  label: tr(
                    context,
                    ru: 'Подтвердите новый пароль',
                    zh: '确认新密码',
                  ),
                  error: _passwordError,
                  obscure: _obscureConfirmPassword,
                  onChanged: (_) => _updateProfile(() => _passwordError = null),
                  onToggle: () => _updateProfile(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  ),
                  action: TextInputAction.done,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    _updateProfile(() {
      _isChangingPassword = false;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
    });
  }

  Future<bool> _savePassword() async {
    final current = _currentPasswordController.text;
    final next = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;
    _updateProfile(
      () => _passwordError = current.isEmpty || next.isEmpty || confirm.isEmpty
          ? tr(context, ru: 'Заполните все поля', zh: '请填写所有字段')
          : next.length < 6
          ? tr(
              context,
              ru: 'Новый пароль должен быть не менее 6 символов',
              zh: '新密码至少需要 6 个字符',
            )
          : next != confirm
          ? tr(context, ru: 'Пароли не совпадают.', zh: '两次密码输入不一致')
          : null,
    );
    if (_passwordError != null) return false;
    _updateProfile(() => _isSavingPassword = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .changePassword(currentPassword: current, newPassword: next);
      if (!mounted) return false;
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Пароль изменён', zh: '密码已更改'),
      );
      return true;
    } catch (error) {
      if (mounted) {
        _updateProfile(
          () => _passwordError = ErrorUtils.getErrorInfo(
            error,
          ).getMessage(context),
        );
      }
      return false;
    } finally {
      if (mounted) _updateProfile(() => _isSavingPassword = false);
    }
  }

  Future<void> _loadPasskeyStatus({bool showLoading = true}) async {
    if (showLoading && mounted) {
      _updateProfile(() => _isLoadingPasskeyStatus = true);
    }

    final passkeyService = ref.read(passkeyAuthServiceProvider);
    try {
      final status = await passkeyService.getCurrentUserPasskeyStatus();
      if (!mounted) return;

      _updateProfile(() {
        _passkeyStatus = status;
        _isLoadingPasskeyStatus = false;
      });
    } catch (error) {
      debugPrint('⚠️ Failed to load passkey status: $error');
      if (!mounted) return;

      _updateProfile(() => _isLoadingPasskeyStatus = false);
    }
  }

  Future<void> _loadPasskeyState() async {
    final passkeyService = ref.read(passkeyAuthServiceProvider);
    final available = await passkeyService.isAvailable();
    if (!mounted) return;

    _updateProfile(() {
      _passkeyAvailable = available;
      _isLoadingPasskeyAvailability = false;
    });

    if (available) {
      await _loadPasskeyStatus();
    } else if (mounted) {
      _updateProfile(() => _isLoadingPasskeyStatus = false);
    }
  }

  Future<void> _bindPasskey() async {
    if (_isBindingPasskey) return;

    FocusScope.of(context).unfocus();
    _updateProfile(() => _isBindingPasskey = true);

    final passkeyService = ref.read(passkeyAuthServiceProvider);

    try {
      final available = await passkeyService.isAvailable();
      if (!mounted) return;

      if (!available) {
        _updateProfile(() => _isBindingPasskey = false);
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Это устройство не поддерживает быстрый вход',
            en: 'This device doesn\'t support a quick entrance',
            be: 'Гэта прылада не падтрымлівае хуткі ўваход',
            zh: '此设备不支持快速入口',
          ),
          isError: true,
        );
        return;
      }

      await passkeyService.registerCurrentUserPasskey();
      if (!mounted) return;

      _updateProfile(() {
        _isBindingPasskey = false;
        _passkeyStatus = PasskeyStatus(
          enabled: true,
          count: (_passkeyStatus?.count ?? 0) > 0 ? _passkeyStatus!.count : 1,
          createdAt: DateTime.now(),
        );
      });
      unawaited(_loadPasskeyStatus(showLoading: false));
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Быстрый вход по Face ID / отпечатку подключён',
          en: 'Fast entry on Face ID / print connected',
          be: 'Хуткі ўваход па Face ID / адбітак падлучаны',
          zh: '在已连接的 Face ID / 打印上快速条目',
        ),
      );
    } catch (error) {
      if (!mounted) return;

      _updateProfile(() => _isBindingPasskey = false);
      _showStyledSnackBar(
        context,
        passkeyService.humanRegistrationMessage(error),
        isError: true,
      );
    }
  }

  Future<void> _confirmAndUnlinkPasskey() async {
    if (_isUnlinkingPasskey) return;

    final confirmed = await confirmCargoProfileAction(
      context,
      title: tr(context, ru: 'Отвязать быстрый вход?', zh: '取消快捷登录？'),
      message: tr(
        context,
        ru: 'При следующем входе потребуется пароль.',
        zh: '下次登录时需要输入密码。',
      ),
      action: tr(context, ru: 'Отвязать', zh: '取消绑定'),
      icon: 'profileFingerprint',
    );

    if (!mounted || confirmed != true) return;
    await _unlinkPasskey();
  }

  Future<void> _unlinkPasskey() async {
    if (_isUnlinkingPasskey) return;

    FocusScope.of(context).unfocus();
    _updateProfile(() => _isUnlinkingPasskey = true);

    final passkeyService = ref.read(passkeyAuthServiceProvider);

    try {
      await passkeyService.unlinkCurrentUserPasskeys();
      if (!mounted) return;

      _updateProfile(() {
        _isUnlinkingPasskey = false;
        _passkeyStatus = const PasskeyStatus(enabled: false, count: 0);
      });
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Быстрый вход отвязан',
          en: 'Quick entrance open',
          be: 'Хуткі ўваход адвязаны',
          zh: '快速入口打开',
        ),
      );
    } catch (error) {
      if (!mounted) return;

      _updateProfile(() => _isUnlinkingPasskey = false);
      _showStyledSnackBar(
        context,
        passkeyService.humanUnlinkMessage(error),
        isError: true,
      );
    }
  }

  Future<void> _logout() async {
    final confirmed = await confirmCargoProfileAction(
      context,
      title: tr(context, ru: 'Выйти из аккаунта?', zh: '退出账号？'),
      message: tr(
        context,
        ru: 'Для следующего входа понадобятся ваши данные.',
        zh: '下次登录时需要提供账号信息。',
      ),
      action: tr(context, ru: 'Выйти', zh: '退出'),
      icon: 'profileExit',
    );
    if (!mounted || !confirmed) return;
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  Widget _buildCompanySection(ClientProfile profile) {
    final agent = profile.agent!;
    final design = CargoDesign(context);
    final company = agent.name.trim();
    final phone = _textOrNull(agent.phone);
    final email = _textOrNull(agent.email);
    final telegram = _textOrNull(agent.companyTelegramUrl);
    final whatsapp = _textOrNull(agent.companyWhatsappUrl);
    final channel = _textOrNull(agent.companyTelegramChannelUrl);
    final vk = _textOrNull(agent.companyVkUrl);
    final website = _textOrNull(agent.companyWebsiteUrl);
    Widget link(
      String label,
      String icon,
      Uri uri,
      CompanyLinkDestination destination,
    ) => OutlinedButton.icon(
      style: design
          .outline(height: 42, radius: 10)
          .copyWith(
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            ),
            textStyle: WidgetStatePropertyAll(
              design.text(13, FontWeight.w800, lineHeight: 18),
            ),
          ),
      onPressed: () => _openCompanyLink(uri, destination: destination),
      icon: CargoIcon(icon, width: 15, color: design.ink),
      label: Text(label),
    );
    return CargoProfileSection(
      title: tr(context, ru: 'Компания', zh: '公司'),
      child: CargoProfileCard(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 47),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  CargoIcon('profileBox', width: 19, color: design.ink),
                  Expanded(
                    child: Text(
                      company.isEmpty
                          ? tr(context, ru: 'Компания', zh: '公司')
                          : company,
                      style: design.text(16, FontWeight.w800, lineHeight: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (phone != null) ...[
            const CargoProfileDivider(),
            CargoProfileRow(
              title: tr(context, ru: 'Телефон', zh: '电话'),
              subtitle: phone,
              icon: 'profilePhone',
              onTap: () => _openCompanyLink(Uri(scheme: 'tel', path: phone)),
            ),
          ],
          if (email != null) ...[
            const CargoProfileDivider(),
            CargoProfileRow(
              title: tr(context, ru: 'Почта', zh: '邮箱'),
              subtitle: email,
              icon: 'profileMail',
              onTap: () => _openCompanyLink(Uri(scheme: 'mailto', path: email)),
            ),
          ],
          if ([
            telegram,
            whatsapp,
            channel,
            vk,
            website,
          ].any((value) => value != null)) ...[
            const CargoProfileDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  if (telegram != null || whatsapp != null)
                    Wrap(
                      spacing: 7,
                      runSpacing: 8,
                      children: [
                        if (telegram != null)
                          link(
                            'Telegram',
                            'profileSend',
                            _messengerUri(telegram, isTelegram: true),
                            CompanyLinkDestination.telegramContact,
                          ),
                        if (whatsapp != null)
                          link(
                            'WhatsApp',
                            'profileChat',
                            _messengerUri(whatsapp),
                            CompanyLinkDestination.whatsapp,
                          ),
                      ],
                    ),
                  if (channel != null || vk != null || website != null)
                    Wrap(
                      spacing: 7,
                      runSpacing: 8,
                      children: [
                        if (channel != null)
                          link(
                            tr(context, ru: 'Канал', zh: '频道'),
                            'profileChannel',
                            _messengerUri(channel, isTelegram: true),
                            CompanyLinkDestination.telegramChannel,
                          ),
                        if (vk != null)
                          link(
                            'VK',
                            'profileExternal',
                            _webUri(vk),
                            CompanyLinkDestination.vk,
                          ),
                        if (website != null)
                          link(
                            tr(context, ru: 'Сайт', zh: '网站'),
                            'profileExternal',
                            _webUri(website),
                            CompanyLinkDestination.website,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _exportInvoices(GlobalKey buttonKey) async {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Сначала выберите код клиента',
          en: 'Select client code first',
          be: 'Спачатку выберыце код кліента',
          zh: '首先选择客户端代码',
        ),
        isError: true,
      );
      return;
    }

    try {
      // PU-H9: для экспорта тянем ВСЕ счета батчами через fetchAllInvoicesForExport.
      // invoicesListProvider обрезается на 100 — раньше юзеры с >100 счетов
      // получали неполный Excel. Передаём ApiClient напрямую — функция
      // не привязана к Ref/WidgetRef, чтобы её было удобно мокать в тестах.
      final invoices = await fetchAllInvoicesForExport(
        ref.read(apiClientProvider),
        clientCode,
      );

      if (!mounted) return;

      if (invoices.isEmpty) {
        if (mounted) {
          _showStyledSnackBar(
            context,
            tr(
              context,
              ru: 'Нет счетов для экспорта',
              en: 'No invoices to export',
              be: 'Няма рахункаў для экспарту',
              zh: '没有可导出的账单',
            ),
            isError: true,
          );
        }
        return;
      }

      // Создаём Excel файл
      final excel = xls.Excel.createExcel();
      final sheet = excel['Счета'];

      // PU-H8: единый список headers, чтобы можно было asserт-нуть длину
      // против количества values ниже. Если кто-то добавит колонку в
      // headers, но забудет про values (или наоборот) — assert упадёт в
      // debug, и баг «всё съехало на одну колонку» не уйдёт в прод.
      sheet.appendRow(invoiceExportHeaders.map(xls.TextCellValue.new).toList());

      // Данные
      for (final invoice in invoices) {
        final row = buildInvoiceExportRow(invoice).map((value) {
          return switch (value) {
            int number => xls.IntCellValue(number),
            double number => xls.DoubleCellValue(number),
            _ => xls.TextCellValue(value.toString()),
          };
        }).toList();
        // PU-H8: страховка от «съехавшей» колонки.
        assert(
          row.length == invoiceExportHeaders.length,
          'Excel export: row.length(${row.length}) != headers.length(${invoiceExportHeaders.length})',
        );
        sheet.appendRow(row);
      }

      // Удаляем дефолтный лист
      excel.delete('Sheet1');

      // Сохраняем
      final bytes = excel.encode();
      if (bytes == null) {
        if (mounted) {
          _showStyledSnackBar(
            context,
            tr(
              context,
              ru: 'Ошибка генерации файла',
              en: 'File Generation Error',
              be: 'Памылка генерацыі файла',
              zh: '文件生成错误',
            ),
            isError: true,
          );
        }
        return;
      }

      final uint8Bytes = Uint8List.fromList(bytes);
      final fileName =
          'Счета_${clientCode}_${DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now())}.xlsx';

      if (!mounted) return;

      final success = await downloadFile(
        bytes: uint8Bytes,
        fileName: fileName,
        shareButtonKey: buttonKey,
      );

      if (!mounted) return;
      if (success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Экспортировано ${invoices.length} счетов',
            en: '${invoices.length} invoices exported',
            be: 'Экспартавана ${invoices.length} рахункаў',
            zh: '出口的${invoices.length}张账单',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Не удалось выгрузить все счета. Проверьте соединение и повторите экспорт.',
            zh: '无法导出全部账单，请检查网络连接后重试。',
          ),
          isError: true,
        );
      }
    }
  }

  Future<void> _exportTracks(GlobalKey buttonKey) async {
    if (_isExportingTracks) return;
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Сначала выберите код клиента',
          en: 'Select client code first',
          be: 'Спачатку выберыце код кліента',
          zh: '首先选择客户端代码',
        ),
        isError: true,
      );
      return;
    }

    setState(() {
      _isExportingTracks = true;
      _trackExportProcessed = 0;
      _trackExportTotal = 0;
    });

    try {
      final apiClient = ref.read(apiClientProvider);
      final tracks = await fetchAllTracksForExport(apiClient, clientCode);
      if (!mounted) return;
      if (tracks.isEmpty) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Нет треков для экспорта',
            en: 'No parcels for export',
            be: 'Няма трэкаў для экспарту',
            zh: '无出口包裹',
          ),
          isError: true,
        );
        return;
      }
      setState(() => _trackExportTotal = tracks.length);

      final excel = xls.Excel.createExcel();
      excel.rename('Sheet1', 'Треки');
      final sheet = excel['Треки'];
      final headerStyle = xls.CellStyle(
        bold: true,
        horizontalAlign: xls.HorizontalAlign.Center,
        verticalAlign: xls.VerticalAlign.Center,
        textWrapping: xls.TextWrapping.WrapText,
      );
      sheet.appendRow(
        trackExportHeaders.map((header) => xls.TextCellValue(header)).toList(),
      );
      for (var column = 0; column < trackExportHeaders.length; column++) {
        sheet
                .cell(
                  xls.CellIndex.indexByColumnRow(
                    columnIndex: column,
                    rowIndex: 0,
                  ),
                )
                .cellStyle =
            headerStyle;
      }

      final embeddedImages = <XlsxEmbeddedImage>[];
      for (var index = 0; index < tracks.length; index++) {
        final row = buildTrackExportRow(tracks[index]);
        sheet.appendRow(
          row.values.map<xls.CellValue>((value) {
            if (value is int) return xls.IntCellValue(value);
            return xls.TextCellValue(value.toString());
          }).toList(),
        );

        final excelRow = index + 1;
        final pendingImages = <Future<_DownloadedExportImage?>>[
          if (row.productImageUrl?.trim().isNotEmpty == true)
            _downloadExportImage(apiClient, row.productImageUrl!),
          ...row.photoReportUrls.map(
            (url) => _downloadExportImage(apiClient, url),
          ),
        ];
        final downloaded = await Future.wait(pendingImages);
        var downloadedIndex = 0;
        if (row.productImageUrl?.trim().isNotEmpty == true) {
          final productImage = downloaded[downloadedIndex++];
          if (productImage != null) {
            embeddedImages.add(
              XlsxEmbeddedImage(
                bytes: productImage.bytes,
                extension: productImage.extension,
                column: 4,
                row: excelRow,
              ),
            );
          } else {
            sheet
                .cell(
                  xls.CellIndex.indexByColumnRow(
                    columnIndex: 4,
                    rowIndex: excelRow,
                  ),
                )
                .value = xls.TextCellValue(
              row.productImageUrl!,
            );
          }
        }

        var reportImageOffset = 0;
        for (; downloadedIndex < downloaded.length; downloadedIndex++) {
          final reportImage = downloaded[downloadedIndex];
          if (reportImage == null) continue;
          embeddedImages.add(
            XlsxEmbeddedImage(
              bytes: reportImage.bytes,
              extension: reportImage.extension,
              column: 8,
              row: excelRow,
              widthPixels: 76,
              heightPixels: 62,
              columnOffsetPixels: 4 + reportImageOffset * 80,
            ),
          );
          reportImageOffset++;
        }
        if (embeddedImages.any((image) => image.row == excelRow)) {
          sheet.setRowHeight(excelRow, 56);
        }
        if (mounted) {
          setState(() => _trackExportProcessed = index + 1);
        }
      }

      const widths = <double>[20, 15, 18, 23, 18, 32, 12, 23, 55];
      for (var column = 0; column < widths.length; column++) {
        sheet.setColumnWidth(column, widths[column]);
      }

      final bytes = excel.encode();
      if (bytes == null) {
        throw StateError('Не удалось сформировать XLSX');
      }
      final resultBytes = embedImagesIntoFirstXlsxSheet(bytes, embeddedImages);
      final fileName =
          'Треки_${clientCode}_${DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now())}.xlsx';
      if (!mounted) return;
      final success = await downloadFile(
        bytes: resultBytes,
        fileName: fileName,
        shareButtonKey: buttonKey,
      );
      if (!mounted) return;
      if (success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Экспортировано ${tracks.length} треков',
            en: '${tracks.length} parcels exported',
            be: 'Экспартавана ${tracks.length} трэкаў',
            zh: '${tracks.length}个出口包裹',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showStyledSnackBar(
          context,
          tr(context, ru: 'Не удалось выгрузить данные', zh: '无法导出数据'),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExportingTracks = false;
          _trackExportProcessed = 0;
          _trackExportTotal = 0;
        });
      }
    }
  }

  Future<_DownloadedExportImage?> _downloadExportImage(
    ApiClient apiClient,
    String sourceUrl,
  ) async {
    try {
      final url = ApiConfig.getMediaUrl(sourceUrl);
      final response = await apiClient.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      final bytes = Uint8List.fromList(data);
      final extension = _detectExportImageExtension(bytes);
      if (extension == null) return null;
      return _DownloadedExportImage(bytes, extension);
    } catch (_) {
      return null;
    }
  }

  String? _detectExportImageExtension(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return null;
  }

  // TODO: удалить после полевого подтверждения новой выгрузки с изображениями.
  // ignore: unused_element
  Future<void> _exportTracksLegacy(GlobalKey buttonKey) async {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Сначала выберите код клиента',
          en: 'Select client code first',
          be: 'Спачатку выберыце код кліента',
          zh: '首先选择客户端代码',
        ),
        isError: true,
      );
      return;
    }

    try {
      final tracks = await fetchAllTracksForExport(
        ref.read(apiClientProvider),
        clientCode,
      );

      if (!mounted) return;

      if (tracks.isEmpty) {
        if (mounted) {
          _showStyledSnackBar(
            context,
            tr(
              context,
              ru: 'Нет треков для экспорта',
              en: 'No parcels for export',
              be: 'Няма трэкаў для экспарту',
              zh: '无出口包裹',
            ),
            isError: true,
          );
        }
        return;
      }

      // Создаём Excel файл по шаблону
      final excel = xls.Excel.createExcel();
      final sheet = excel['Треки'];

      // Стиль для заголовков
      final headerStyle = xls.CellStyle(
        bold: true,
        horizontalAlign: xls.HorizontalAlign.Center,
        verticalAlign: xls.VerticalAlign.Center,
        textWrapping: xls.TextWrapping.WrapText,
      );

      // Row 1: Основные заголовки
      // A1: Трек номер (merged A1:A2)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        ..value = xls.TextCellValue('Трек номер')
        ..cellStyle = headerStyle;

      // B1: Статус (merged B1:B2)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0))
        ..value = xls.TextCellValue('Статус')
        ..cellStyle = headerStyle;

      // C1: О товаре (merged C1:D1)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0))
        ..value = xls.TextCellValue('О товаре')
        ..cellStyle = headerStyle;

      // E1: Вопрос по треку (merged E1:F1)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 0))
        ..value = xls.TextCellValue('Вопрос по треку')
        ..cellStyle = headerStyle;

      // G1: Комментарий по треку (merged G1:G2)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 0))
        ..value = xls.TextCellValue('Комментарий по треку')
        ..cellStyle = headerStyle;

      // H1: Сборка (merged H1:L1)
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: 0))
        ..value = xls.TextCellValue('Сборка')
        ..cellStyle = headerStyle;

      // Row 2: Подзаголовки
      // C2: Наименование
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 1))
        ..value = xls.TextCellValue('Наименование')
        ..cellStyle = headerStyle;

      // D2: Количество
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 1))
        ..value = xls.TextCellValue('Количество')
        ..cellStyle = headerStyle;

      // E2: Вопрос
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 1))
        ..value = xls.TextCellValue('Вопрос')
        ..cellStyle = headerStyle;

      // F2: Ответ
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 1))
        ..value = xls.TextCellValue('Ответ')
        ..cellStyle = headerStyle;

      // H2: Наименование сборки
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: 1))
        ..value = xls.TextCellValue('Наименование сборки')
        ..cellStyle = headerStyle;

      // I2: Наименование тарифа
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: 1))
        ..value = xls.TextCellValue('Наименование тарифа')
        ..cellStyle = headerStyle;

      // J2: Стоимость тарифа
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: 1))
        ..value = xls.TextCellValue('Стоимость тарифа')
        ..cellStyle = headerStyle;

      // K2: Тип упаковки
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: 1))
        ..value = xls.TextCellValue('Тип упаковки')
        ..cellStyle = headerStyle;

      // L2: Стоимость упаковки
      sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: 1))
        ..value = xls.TextCellValue('Стоимость упаковки')
        ..cellStyle = headerStyle;

      // Merge cells для заголовков
      sheet.merge(
        xls.CellIndex.indexByString('A1'),
        xls.CellIndex.indexByString('A2'),
      ); // Трек номер
      sheet.merge(
        xls.CellIndex.indexByString('B1'),
        xls.CellIndex.indexByString('B2'),
      ); // Статус
      sheet.merge(
        xls.CellIndex.indexByString('C1'),
        xls.CellIndex.indexByString('D1'),
      ); // О товаре
      sheet.merge(
        xls.CellIndex.indexByString('E1'),
        xls.CellIndex.indexByString('F1'),
      ); // Вопрос по треку
      sheet.merge(
        xls.CellIndex.indexByString('G1'),
        xls.CellIndex.indexByString('G2'),
      ); // Комментарий
      sheet.merge(
        xls.CellIndex.indexByString('H1'),
        xls.CellIndex.indexByString('L1'),
      ); // Сборка

      // Данные начинаются с row 3 (index 2)
      int rowIndex = 2;
      for (final track in tracks) {
        // A: Трек номер
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 0,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          track.code,
        );

        // B: Статус
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 1,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          track.status,
        );

        // C: Наименование товара
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 2,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          track.productInfo?.name ?? '',
        );

        // D: Количество
        final quantity = track.productInfo?.quantity ?? 0;
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 3,
                rowIndex: rowIndex,
              ),
            )
            .value = quantity > 0
            ? xls.IntCellValue(quantity)
            : xls.TextCellValue('');

        // E: Вопрос (собираем все вопросы)
        final questions = track.questions
            .where((q) => q.status != 'cancelled')
            .map((q) => q.question)
            .join('\n');
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 4,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          questions,
        );

        // F: Ответ (собираем все ответы)
        final answers = track.questions
            .where(
              (q) =>
                  q.status != 'cancelled' &&
                  q.answer != null &&
                  q.answer!.isNotEmpty,
            )
            .map((q) => q.answer!)
            .join('\n');
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 5,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          answers,
        );

        // G: Комментарий по треку
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 6,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          track.comment ?? '',
        );

        // H: Наименование сборки
        final assemblyName =
            track.assembly?.name ?? track.assembly?.number ?? '';
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 7,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          assemblyName,
        );

        // I: Наименование тарифа
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 8,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          track.assembly?.tariffName ?? '',
        );

        // J: Стоимость тарифа
        final tariffCost = track.assembly?.tariffCost;
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 9,
                rowIndex: rowIndex,
              ),
            )
            .value = tariffCost != null
            ? xls.DoubleCellValue(tariffCost)
            : xls.TextCellValue('');

        // K: Тип упаковки
        final packagingTypes = track.assembly?.packagingTypes.join(', ') ?? '';
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 10,
                rowIndex: rowIndex,
              ),
            )
            .value = xls.TextCellValue(
          packagingTypes,
        );

        // L: Стоимость упаковки
        final packagingCost = track.assembly?.packagingCost;
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(
                columnIndex: 11,
                rowIndex: rowIndex,
              ),
            )
            .value = packagingCost != null
            ? xls.DoubleCellValue(packagingCost)
            : xls.TextCellValue('');

        rowIndex++;
      }

      // Устанавливаем ширину колонок
      sheet.setColumnWidth(0, 20); // A: Трек номер
      sheet.setColumnWidth(1, 15); // B: Статус
      sheet.setColumnWidth(2, 25); // C: Наименование
      sheet.setColumnWidth(3, 12); // D: Количество
      sheet.setColumnWidth(4, 30); // E: Вопрос
      sheet.setColumnWidth(5, 30); // F: Ответ
      sheet.setColumnWidth(6, 25); // G: Комментарий
      sheet.setColumnWidth(7, 20); // H: Наименование сборки
      sheet.setColumnWidth(8, 20); // I: Наименование тарифа
      sheet.setColumnWidth(9, 15); // J: Стоимость тарифа
      sheet.setColumnWidth(10, 25); // K: Тип упаковки
      sheet.setColumnWidth(11, 18); // L: Стоимость упаковки

      // Удаляем дефолтный лист
      excel.delete('Sheet1');

      // Сохраняем
      final bytes = excel.encode();
      if (bytes == null) {
        if (mounted) {
          _showStyledSnackBar(
            context,
            tr(
              context,
              ru: 'Ошибка генерации файла',
              en: 'File Generation Error',
              be: 'Памылка генерацыі файла',
              zh: '文件生成错误',
            ),
            isError: true,
          );
        }
        return;
      }

      final uint8Bytes = Uint8List.fromList(bytes);
      final fileName =
          'Треки_${clientCode}_${DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now())}.xlsx';

      if (!mounted) return;

      final success = await downloadFile(
        bytes: uint8Bytes,
        fileName: fileName,
        shareButtonKey: buttonKey,
      );

      if (!mounted) return;
      if (success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Экспортировано ${tracks.length} треков',
            en: '${tracks.length} parcels exported',
            be: 'Экспартавана ${tracks.length} трэкаў',
            zh: '${tracks.length}个出口包裹',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showStyledSnackBar(
          context,
          tr(context, ru: 'Не удалось выгрузить данные', zh: '无法导出数据'),
          isError: true,
        );
      }
    }
  }
}

class _TrackExportProgressOverlay extends StatelessWidget {
  const _TrackExportProgressOverlay({
    required this.processed,
    required this.total,
  });
  final int processed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final progress = total > 0 ? (processed / total).clamp(0.0, 1.0) : null;
    return AbsorbPointer(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: ColoredBox(
          color: const Color(0x57171611),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 392),
                child: Container(
                  decoration: design.box(radius: 20),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 13,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          const CargoProfileIcon('profileFile'),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                ru: 'Подготавливаем Excel',
                                zh: '正在生成 Excel',
                              ),
                              style: design.text(
                                21,
                                FontWeight.w800,
                                lineHeight: 25,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        tr(
                          context,
                          ru: 'Обрабатываем треки и загружаем фотографии.',
                          zh: '正在处理运单并下载照片。',
                        ),
                        style: design.text(
                          14,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 19,
                        ),
                      ),
                      LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: design.accent,
                        backgroundColor: design.muted,
                      ),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Text(
                              total > 0
                                  ? tr(
                                      context,
                                      ru: 'Готово $processed из $total треков',
                                      en: '$processed of $total parcels completed',
                                      be: 'Гатова $processed з $total трэкаў',
                                      zh: '已完成 $processed / $total 个运单',
                                    )
                                  : tr(
                                      context,
                                      ru: 'Загружаем список треков…',
                                      zh: '正在获取运单列表…',
                                    ),
                              style: design.text(
                                13,
                                FontWeight.w600,
                                color: design.secondary,
                              ),
                            ),
                          ),
                          if (progress != null)
                            Text(
                              '${(progress * 100).round()}%',
                              style: design.text(14, FontWeight.w800),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadedExportImage {
  final Uint8List bytes;
  final String extension;

  const _DownloadedExportImage(this.bytes, this.extension);
}
