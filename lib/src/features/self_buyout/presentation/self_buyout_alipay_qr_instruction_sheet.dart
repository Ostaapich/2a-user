import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'self_buyout_ui.dart';

class SelfBuyoutAlipayQrInstructionSheet extends StatefulWidget {
  final bool? initialAlipayTopUpExperienced;

  const SelfBuyoutAlipayQrInstructionSheet({
    super.key,
    this.initialAlipayTopUpExperienced,
  });

  @override
  State<SelfBuyoutAlipayQrInstructionSheet> createState() =>
      _SelfBuyoutAlipayQrInstructionSheetState();
}

class _SelfBuyoutAlipayQrInstructionSheetState
    extends State<SelfBuyoutAlipayQrInstructionSheet> {
  final _controller = PageController();
  int _page = 0;
  bool? _alipayTopUpExperienced;

  @override
  void initState() {
    super.initState();
    _alipayTopUpExperienced = widget.initialAlipayTopUpExperienced;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final answer = _alipayTopUpExperienced;
    final continueWithAnswer = answer == null
        ? null
        : () => Navigator.of(context).pop(answer);
    final steps = [
      (
        tr(context, ru: 'Откройте Pay/Receive', zh: '打开收付款'),
        tr(
          context,
          ru: 'На главном экране Alipay нажмите Pay/Receive.',
          zh: '在支付宝首页点击“收付款”。',
        ),
      ),
      (
        tr(context, ru: 'Выберите Receive', zh: '选择收款'),
        tr(
          context,
          ru: 'В разделе Pay/Receive переключитесь на получение.',
          zh: '在“收付款”页面选择“收款”。',
        ),
      ),
      (
        tr(context, ru: 'Сохраните QR-код', zh: '保存二维码'),
        tr(
          context,
          ru: 'Нажмите Save image и приложите QR в заявке.',
          zh: '点击“保存图片”，然后将二维码上传到申请中。',
        ),
      ),
    ];
    return SelfBuyoutSheet(
      title: tr(context, ru: 'QR-код для получения юаней', zh: '人民币收款二维码'),
      subtitle: tr(
        context,
        ru: 'Где найти и сохранить QR в Alipay',
        zh: '如何在支付宝中找到并保存二维码',
      ),
      trainingDismiss: true,
      body: Column(
        spacing: 12,
        children: [
          SelfBuyoutPanel(
            child: Column(
              spacing: 8,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          ru: 'Шаг ${_page + 1} из ${steps.length}',
                          en: 'Step ${_page + 1} out of ${steps.length}',
                          be: 'Крок ${_page + 1} з ${steps.length}',
                          zh: '第 ${_page + 1} 步，共 ${steps.length} 步',
                        ),
                        style: design.text(13, FontWeight.w700, lineHeight: 18),
                      ),
                    ),
                    for (var index = 0; index < steps.length; index++)
                      Semantics(
                        button: true,
                        selected: index == _page,
                        label: tr(
                          context,
                          ru: 'Шаг ${index + 1}',
                          en: 'Step ${index + 1}',
                          be: 'Крок ${index + 1}',
                          zh: '第 ${index + 1} 步',
                        ),
                        child: InkWell(
                          onTap: () => _controller.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                          ),
                          child: SizedBox(
                            width: 28,
                            height: 24,
                            child: Center(
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: index == _page
                                      ? design.accent
                                      : design.border,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(
                  height: 222,
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: steps.length,
                    onPageChanged: (index) => setState(() => _page = index),
                    itemBuilder: (context, index) => Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Flexible(
                          flex: 2,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/images/cargo_home/selfBuyoutAlipay${index + 1}.png',
                              width: 125,
                              height: 218,
                              fit: BoxFit.contain,
                              alignment: Alignment.topCenter,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: ListView(
                            primary: false,
                            children: [
                              Text(
                                steps[index].$1,
                                style: design.text(
                                  18,
                                  FontWeight.w800,
                                  lineHeight: 22,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                steps[index].$2,
                                style: design.text(
                                  13,
                                  FontWeight.w600,
                                  color: design.secondary,
                                  lineHeight: 18,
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
            ),
          ),
          SelfBuyoutPanel(
            spacing: 9,
            title: tr(
              context,
              ru: 'Пополняли Alipay хотя бы три раза?',
              zh: '支付宝充值过至少三次吗？',
            ),
            child: Row(
              spacing: 8,
              children: [
                for (final experienced in [true, false])
                  Expanded(
                    child: TrainingTarget(
                      id: experienced
                          ? 'selfbuyout.experience.yes'
                          : 'selfbuyout.experience.no',
                      child: Semantics(
                        selected: answer == experienced,
                        child: answer == experienced
                            ? SelfBuyoutPrimaryButton(
                                label: _answerLabel(experienced),
                                height: 47,
                                onTap: () => _setAnswer(experienced),
                              )
                            : SelfBuyoutSecondaryButton(
                                label: _answerLabel(experienced),
                                height: 47,
                                onTap: () => _setAnswer(experienced),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      footer: TrainingTarget(
        id: answer == null
            ? 'selfbuyout.instruction.continue.waiting'
            : 'selfbuyout.instruction.continue',
        onActivate: continueWithAnswer,
        child: SelfBuyoutPrimaryButton(
          label: tr(context, ru: 'Понятно, продолжить', zh: '明白，继续'),
          onTap: continueWithAnswer,
        ),
      ),
    );
  }

  String _answerLabel(bool value) =>
      value ? tr(context, ru: 'Да', zh: '是') : tr(context, ru: 'Нет', zh: '否');

  void _setAnswer(bool value) =>
      setState(() => _alipayTopUpExperienced = value);
}
