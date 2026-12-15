part of 'pipeline_screen.dart';

const _columnGap = 12.0;
const _columnMinWidth = 260.0;
const _columnMaxWidth = 340.0;

/// Columnas que caben enteras en [available] píxeles y el ancho de cada una.
@visibleForTesting
({int perPage, double width}) pipelineColumnLayout(
  double available,
  int count,
) {
  final fit = ((available + _columnGap) / (_columnMinWidth + _columnGap))
      .floor()
      .clamp(1, count);
  final width = ((available - (fit - 1) * _columnGap) / fit).clamp(
    _columnMinWidth,
    _columnMaxWidth,
  );
  return (perPage: fit, width: width);
}

/// Etapas en columnas horizontales.
///
/// El ancho se ajusta para que en pantalla quepa un número entero de columnas
/// (nunca una cortada a la mitad). Si hay más etapas que las que caben, la
/// barra de desplazamiento queda visible y las flechas mueven una página.
class _StageColumns extends StatefulWidget {
  const _StageColumns({required this.count, required this.builder});

  final int count;
  final Widget Function(BuildContext context, int index) builder;

  @override
  State<_StageColumns> createState() => _StageColumnsState();
}

class _StageColumnsState extends State<_StageColumns> {
  final _controller = ScrollController();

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
                      '${widget.count} etapas',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    IconButton(
                      tooltip: 'Etapas anteriores',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _page(-1, pageExtent),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: 'Etapas siguientes',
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
                  separatorBuilder: (_, _) => const SizedBox(width: _columnGap),
                  itemBuilder: (context, index) => SizedBox(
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
