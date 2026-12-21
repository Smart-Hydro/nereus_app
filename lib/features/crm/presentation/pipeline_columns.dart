import 'package:flutter/material.dart';

const _columnGap = 12.0;
const _columnMinWidth = 260.0;
const _columnMaxWidth = 340.0;

/// Columnas que caben enteras en [available] píxeles y el ancho de cada una.
({int perPage, double width}) pipelineColumnLayout(
  double available,
  int count, {
  double minWidth = _columnMinWidth,
}) {
  final fit = ((available + _columnGap) / (minWidth + _columnGap))
      .floor()
      .clamp(1, count);
  final width = ((available - (fit - 1) * _columnGap) / fit).clamp(
    minWidth,
    _columnMaxWidth,
  );
  return (perPage: fit, width: width);
}

/// Columnas de un tablero (Pipeline y Prospectos) en horizontal.
///
/// El ancho se ajusta para que en pantalla quepa un número entero de columnas
/// (nunca una cortada a la mitad). Si hay más etapas que las que caben, la
/// barra de desplazamiento queda visible y las flechas mueven una página.
class KanbanColumns extends StatefulWidget {
  const KanbanColumns({
    super.key,
    required this.count,
    required this.builder,
    this.noun = 'etapas',
    this.minWidth = _columnMinWidth,
    this.initialOffset = 0,
    this.onOffset,
    this.columnKeys,
  });

  /// Posición horizontal con la que arranca y aviso al desplazarse; así el
  /// tablero puede volver donde estaba.
  final double initialOffset;
  final ValueChanged<double>? onOffset;

  /// Plural femenino de las columnas: "etapas", "columnas".
  final String noun;
  final double minWidth;

  final int count;
  final List<Key>? columnKeys;
  final Widget Function(BuildContext context, int index) builder;

  @override
  State<KanbanColumns> createState() => _KanbanColumnsState();
}

class _KanbanColumnsState extends State<KanbanColumns> {
  late final _controller = ScrollController(
    initialScrollOffset: widget.initialOffset,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.onOffset?.call(_controller.offset));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _page(int direction, double pageExtent) {
    final target = (_controller.offset + direction * pageExtent).clamp(
      0.0,
      _controller.position.maxScrollExtent,
    );
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxWidth - 32;
        final (:perPage, :width) = pipelineColumnLayout(
          available,
          widget.count,
          minWidth: widget.minWidth,
        );
        final overflow = widget.count > perPage;
        final pageExtent = perPage * (width + _columnGap);
        return Column(
          children: [
            if (overflow)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${widget.count} ${widget.noun}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    IconButton(
                      tooltip: '${_capital(widget.noun)} anteriores',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _page(-1, pageExtent),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: '${_capital(widget.noun)} siguientes',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _page(1, pageExtent),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Scrollbar(
                controller: _controller,
                thumbVisibility: overflow,
                child: ListView.separated(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: widget.count,
                  findItemIndexCallback: widget.columnKeys == null
                      ? null
                      : (key) {
                          final index = widget.columnKeys!.indexOf(key);
                          return index < 0 ? null : index;
                        },
                  separatorBuilder: (_, _) => const SizedBox(width: _columnGap),
                  itemBuilder: (context, index) => SizedBox(
                    key: widget.columnKeys?[index],
                    width: width,
                    child: widget.builder(context, index),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _capital(String text) => text[0].toUpperCase() + text.substring(1);
