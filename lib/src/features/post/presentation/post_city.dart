import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_widgets.dart';

Future<PostRecord?> pickPostCity(BuildContext context) {
  final d = PostDesign(context);
  if (d.wide) {
    return showDialog<PostRecord>(
      context: context,
      barrierColor: const Color(0x96081d21),
      builder: (_) => Theme(
        data: d.theme,
        child: Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(d.radius),
            side: BorderSide(color: d.border),
          ),
          backgroundColor: d.surface,
          child: const SizedBox(
            width: 480,
            height: 328,
            child: _PostCitySearch(),
          ),
        ),
      ),
    );
  }
  return showBlurredModalBottomSheet<PostRecord>(
    context: context,
    isScrollControlled: true,
    backgroundColor: d.surface,
    barrierColor: const Color(0x8c081d21),
    backdropBlurSigma: 0,
    shape: RoundedRectangleBorder(
      side: BorderSide(color: d.border),
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(d.bubble ? 27 : 20),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    useRootNavigator: true,
    builder: (context) =>
        Theme(data: PostDesign(context).theme, child: const _PostCitySearch()),
  );
}

class _PostCitySearch extends ConsumerStatefulWidget {
  const _PostCitySearch();
  @override
  ConsumerState<_PostCitySearch> createState() => _PostCitySearchState();
}

class _PostCitySearchState extends ConsumerState<_PostCitySearch> {
  Timer? _timer;
  String _query = '';
  int _version = 0;
  List<PostRecord>? _items;
  Object? _error;
  bool _loading = false;
  void _change(String value, {bool now = false}) {
    _timer?.cancel();
    final query = value.trim();
    final version = ++_version;
    setState(() {
      _query = query;
      _items = null;
      _error = null;
      _loading = query.length >= 2;
    });
    if (!_loading) return;
    _timer = Timer(
      now ? Duration.zero : const Duration(milliseconds: 350),
      () async {
        try {
          final result = await ref.read(postApiProvider).cities(query);
          if (mounted && version == _version) setState(() => _items = result);
        } catch (error) {
          if (mounted && version == _version) setState(() => _error = error);
        } finally {
          if (mounted && version == _version) setState(() => _loading = false);
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final title = tr(context, ru: 'Город получения', zh: '收货城市');
    return Material(
      color: d.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 348, maxHeight: 450),
        child: ListView(
          padding: d.wide
              ? const EdgeInsets.fromLTRB(24, 18, 24, 18)
              : const EdgeInsets.fromLTRB(16, 11, 16, 26),
          shrinkWrap: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            if (!d.wide) ...[
              Center(
                child: Container(
                  height: 4,
                  width: 36,
                  decoration: BoxDecoration(
                    color: d.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 7),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: d.text(d.wide ? 25 : 23, FontWeight.w800),
                  ),
                ),
                IconButton.outlined(
                  tooltip: tr(context, ru: 'Закрыть', zh: '关闭'),
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    minimumSize: Size.square(d.wide ? 44 : 43),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                    backgroundColor: d.inset,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(d.controlRadius),
                    ),
                  ),
                  icon: Icon(Icons.close, size: d.wide ? 22 : 21, color: d.ink),
                ),
              ],
            ),
            const SizedBox(height: 17),
            TextField(
              key: const ValueKey('post.city.search'),
              autofocus: true,
              maxLength: 80,
              onChanged: _change,
              onSubmitted: (s) => _change(s, now: true),
              textInputAction: TextInputAction.search,
              style: d.text(
                d.wide ? 15 : 16,
                FontWeight.w500,
                height: d.wide ? 18 / 15 : 19 / 16,
              ),
              decoration: InputDecoration(
                hintText: tr(
                  context,
                  ru: 'Начните вводить город',
                  zh: '输入城市名称',
                ),
                counterText: '',
                fillColor: d.inset,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 14.5,
                  horizontal: 9,
                ),
                prefixIconConstraints: BoxConstraints.tightFor(
                  width: d.wide ? 39 : 40,
                ),
                prefixIcon: const Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: PostIcon('search', size: 21),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const AppSkeleton(
                kind: SkeletonKind.row,
                post: true,
                framed: false,
                height: 153,
              )
            else if (_error != null) ...[
              Text(
                postErrorText(context, _error!),
                style: d.text(14, FontWeight.w600),
              ),
              TextButton(
                onPressed: () => _change(_query, now: true),
                child: Text(tr(context, ru: 'Повторить', zh: '重试')),
              ),
            ] else if (_items?.isEmpty == true)
              Text(
                tr(
                  context,
                  ru: 'Город не найден. Проверьте название.',
                  zh: '未找到城市，请检查名称。',
                ),
              )
            else if (_items == null)
              Text(
                tr(context, ru: 'Введите хотя бы две буквы.', zh: '请至少输入两个字符。'),
                style: d.text(14, FontWeight.w600, color: d.secondary),
              )
            else
              for (final city in _items!) ...[
                DecoratedBox(
                  decoration: d.wide
                      ? const BoxDecoration()
                      : d.card(color: d.inset, shadow: false),
                  child: Padding(
                    padding: d.wide
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                    child: PostInfoRow(
                      icon: 'pin',
                      title: city['city'].toString(),
                      value: city['region']?.toString() ?? '',
                      onTap: () => Navigator.pop(context, city),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
