import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../utils/locale_text.dart';
import 'app_search_field.dart';
import 'cargo_design.dart';

/// Searches the rendered document while preserving links and text selection.
class SearchableDocument extends StatefulWidget {
  const SearchableDocument({
    super.key,
    required this.contentIdentity,
    required this.child,
    this.cargo = false,
  });

  final String contentIdentity;
  final Widget child;
  final bool cargo;

  @override
  State<SearchableDocument> createState() => _SearchableDocumentState();
}

typedef _DocumentMatch = (BuildContext, TextSelection);

class _SearchableDocumentState extends State<SearchableDocument> {
  final _controller = TextEditingController();
  final _documentKey = GlobalKey();
  List<_DocumentMatch> _matches = [];
  int _selected = 0;
  String _query = '';

  @override
  void didUpdateWidget(SearchableDocument oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentIdentity != widget.contentIdentity) {
      _find(_controller.text);
    }
  }

  void _find(String value) {
    final query = value.trim().toLowerCase();
    setState(() {
      _query = query;
      _selected = 0;
      _matches = [];
    });
    if (query.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || query != _query) return;
      final matches = <_DocumentMatch>[];
      final pattern = RegExp(RegExp.escape(value.trim()), caseSensitive: false);
      void visit(Element element) {
        final widget = element.widget;
        String? text;
        if (widget is SelectableText) {
          text = widget.data ?? widget.textSpan?.toPlainText();
        } else if (widget is RichText) {
          text = widget.text.toPlainText();
        } else if (widget is Text) {
          text = widget.data ?? widget.textSpan?.toPlainText();
        }
        if (text != null) {
          final occurrences = pattern.allMatches(text);
          for (final match
              in this.widget.cargo ? occurrences : occurrences.take(1)) {
            matches.add((
              element,
              TextSelection(baseOffset: match.start, extentOffset: match.end),
            ));
          }
          return;
        }
        element.visitChildElements(visit);
      }

      (_documentKey.currentContext as Element?)?.visitChildElements(visit);
      if (!mounted || query != _query) return;
      setState(() => _matches = matches);
    });
  }

  Future<void> _goTo(int index) async {
    if (_matches.isEmpty) return;
    final selected = (index + _matches.length) % _matches.length;
    final (target, selection) = _matches[selected];
    if (!target.mounted) {
      _find(_controller.text);
      return;
    }
    setState(() => _selected = selected);
    FocusScope.of(context).unfocus();
    if (widget.cargo) {
      final box = _findTextBox(target.findRenderObject());
      if (box != null && box.attached && box.hasSize) {
        final rect = _selectionRects(box, selection).firstOrNull;
        final viewport = RenderAbstractViewport.maybeOf(box);
        final scroll = Scrollable.maybeOf(target)?.position;
        if (rect != null && viewport != null && scroll != null) {
          final offset = viewport
              .getOffsetToReveal(box, .15, rect: rect)
              .offset;
          await scroll.animateTo(
            offset.clamp(scroll.minScrollExtent, scroll.maxScrollExtent),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
          return;
        }
      }
    }
    await Scrollable.ensureVisible(
      target,
      alignment: .15,
      duration: const Duration(milliseconds: 250),
    );
    if (!mounted) return;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final result = _matches.isEmpty
        ? tr(context, ru: 'Совпадений нет', zh: '未找到匹配内容')
        : tr(
            context,
            ru: widget.cargo
                ? '${_selected + 1} из ${_matches.length}'
                : 'Фрагмент ${_selected + 1} из ${_matches.length}',
            en: '${_selected + 1} of ${_matches.length}',
            be: '${_selected + 1} з ${_matches.length}',
            zh: '第 ${_selected + 1} / ${_matches.length} 段',
          );
    final actions = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          result,
          style: widget.cargo
              ? design.text(12, FontWeight.w700, color: design.secondary)
              : null,
        ),
        for (final previous in [true, false])
          IconButton(
            tooltip: previous
                ? tr(context, ru: 'Предыдущий фрагмент', zh: '上一段')
                : tr(context, ru: 'Следующий фрагмент', zh: '下一段'),
            onPressed: _matches.isEmpty
                ? null
                : () => _goTo(_selected + (previous ? -1 : 1)),
            style: widget.cargo
                ? IconButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(31, 44),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: design.ink,
                  )
                : null,
            icon: widget.cargo
                ? CargoIcon(
                    previous ? 'helpSearchUp' : 'helpSearchDown',
                    width: 13,
                    color: design.ink,
                  )
                : Icon(previous ? Icons.arrow_upward : Icons.arrow_downward),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final inlineResults =
            widget.cargo &&
            _matches.isNotEmpty &&
            constraints.maxWidth >= 350 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.25;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSearchField(
              cargo: widget.cargo,
              radius: widget.cargo ? 11 : null,
              cargoIcon: 'helpSearch',
              cargoClearIcon: 'helpSearchClose',
              prefixWidth: 38,
              trailingBeforeClear: true,
              controller: _controller,
              hintText: tr(context, ru: 'Поиск по тексту', zh: '搜索文档内容'),
              onChanged: _find,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _goTo(_selected),
              trailingAction: _query.isNotEmpty && inlineResults
                  ? actions
                  : null,
            ),
            if (_query.isNotEmpty && !inlineResults)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(alignment: Alignment.centerLeft, child: actions),
              ),
            SizedBox(height: widget.cargo ? 12 : 16),
            CustomPaint(
              foregroundPainter: widget.cargo && _matches.isNotEmpty
                  ? _MatchHighlights(
                      _documentKey,
                      _matches,
                      _selected,
                      design.dark
                          ? const Color(0xFFF9C881)
                          : const Color(0xFFB67A39),
                    )
                  : null,
              child: KeyedSubtree(key: _documentKey, child: widget.child),
            ),
          ],
        );
      },
    );
  }
}

RenderBox? _findTextBox(RenderObject? object) {
  if (object is RenderParagraph) return object;
  if (object is RenderEditable) return object;
  RenderBox? result;
  object?.visitChildren((child) => result ??= _findTextBox(child));
  return result;
}

Iterable<Rect> _selectionRects(RenderBox box, TextSelection selection) {
  final rectangles = switch (box) {
    RenderParagraph() => box.getBoxesForSelection(selection),
    RenderEditable() => box.getBoxesForSelection(selection),
    _ => const [],
  };
  return rectangles.map((rectangle) => rectangle.toRect());
}

class _MatchHighlights extends CustomPainter {
  _MatchHighlights(this.document, this.matches, this.selected, this.color);

  final GlobalKey document;
  final List<_DocumentMatch> matches;
  final int selected;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final root = document.currentContext?.findRenderObject();
    if (root == null || !root.attached) return;
    final paint = Paint();
    for (var index = 0; index < matches.length; index++) {
      final (context, selection) = matches[index];
      if (!context.mounted) continue;
      final box = _findTextBox(context.findRenderObject());
      if (box == null || !box.attached || !box.hasSize) continue;
      final transform = box.getTransformTo(root);
      paint.color = color.withValues(alpha: selected == index ? .32 : .16);
      for (final rectangle in _selectionRects(box, selection)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            MatrixUtils.transformRect(transform, rectangle),
            const Radius.circular(3),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MatchHighlights oldDelegate) =>
      oldDelegate.matches != matches ||
      oldDelegate.selected != selected ||
      oldDelegate.color != color;
}
