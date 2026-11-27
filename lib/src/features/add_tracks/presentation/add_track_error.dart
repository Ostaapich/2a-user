import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/add_tracks_result.dart';

String trackErrorMessage(BuildContext context, Object error) {
  if (error is DioException) {
    final response = error.response;
    final data = response?.data;
    if (data is Map && data['code'] == 'CLIENT_CODE_INACTIVE') {
      return tr(
        context,
        ru: 'Код клиента заблокирован. Выберите активный код.',
        zh: '客户代码已停用。请选择有效代码。',
      );
    }
    if (response?.statusCode == 403) {
      return tr(
        context,
        ru: 'Нет доступа к выбранному коду клиента.',
        zh: '您无权使用所选客户代码。',
      );
    }
    if (response?.statusCode == 404) {
      return tr(
        context,
        ru: 'Код клиента не найден. Проверьте выбранный код.',
        zh: '未找到客户代码，请检查所选代码。',
      );
    }
    if (response?.statusCode == 400) {
      return tr(
        context,
        ru: 'Проверьте код клиента и введённые трек-номера.',
        zh: '请检查客户代码和输入的运单号。',
      );
    }
  }
  return ErrorUtils.getErrorInfo(error).getMessage(context);
}

String skippedTrackReason(BuildContext context, SkippedTrack track) {
  if (track.reasonCode == 'track_number_conflict') {
    return tr(
      context,
      ru: 'Номер уже зарегистрирован для другого кода.',
      zh: '此运单号已在其他客户代码下登记。',
    );
  }
  return tr(context, ru: 'Уже существует в базе', zh: '已存在于系统中');
}
