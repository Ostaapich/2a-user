import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'cargo_design.dart';

Future<bool> confirmCargoDestructiveAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required String cancelLabel,
  required String icon,
  bool stackActions = false,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x57171611),
      builder: (dialogContext) {
        final design = CargoDesign(dialogContext);
        final danger = design.dangerInk;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: stackActions ? 16 : 24,
              vertical: 20,
            ),
            constraints: BoxConstraints(maxWidth: stackActions ? 408 : 392),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(stackActions ? 21 : 20),
              side: BorderSide(color: design.border),
            ),
            backgroundColor: design.surface,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(stackActions ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: 13,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: design.dangerFill,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: CargoIcon(
                          icon,
                          width: 19,
                          height: 19,
                          color: danger,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          title,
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
                    message,
                    style: design.text(
                      14,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 20,
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final actionHeight = stackActions ? 46.0 : 52.0;
                      final actionText = WidgetStatePropertyAll(
                        design.text(
                          stackActions ? 14 : 15,
                          FontWeight.w800,
                          lineHeight: stackActions ? 19 : 20,
                        ),
                      );
                      final cancel = OutlinedButton(
                        style: design
                            .outline(radius: 12, height: actionHeight)
                            .copyWith(textStyle: actionText),
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: stackActions
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(cancelLabel),
                              )
                            : Text(cancelLabel, textAlign: TextAlign.center),
                      );
                      final confirm = FilledButton(
                        style: design
                            .filled(height: actionHeight)
                            .copyWith(
                              backgroundColor: WidgetStatePropertyAll(
                                design.dangerFill,
                              ),
                              foregroundColor: WidgetStatePropertyAll(danger),
                              textStyle: actionText,
                            ),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: Text(action, textAlign: TextAlign.center),
                      );
                      if (stackActions) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [cancel, confirm],
                        );
                      }
                      return Row(
                        spacing: 8,
                        children: [
                          SizedBox(
                            width: math.min(
                              112,
                              (constraints.maxWidth - 8) * .4,
                            ),
                            child: cancel,
                          ),
                          Expanded(child: confirm),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ) ??
    false;
