import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

/// PNG aplanado que aprobó la persona y las notas ligadas a sus marcas.
class CaptureResult {
  const CaptureResult(this.bytes, this.notes);
  final Uint8List bytes;

  /// Una línea por marca con nota: «1. texto». El número está dibujado en el PNG.
  final List<String> notes;
}

Future<CaptureResult?> editCapture(BuildContext context, Uint8List bytes) =>
    showDialog<CaptureResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _Editor(bytes),
    );

class _Editor extends StatefulWidget {
  const _Editor(this.bytes);
  final Uint8List bytes;
  @override
  State<_Editor> createState() => _EditorState();
}

class _Mark {
  _Mark(Offset point, this.color, this.width) : points = [point];
  final List<Offset> points;
  final note = TextEditingController();
  int number = 0;
  final Color? color;
  final double width;
}

class _EditorState extends State<_Editor> {
  static const _colors = {
    'Rojo': Color(0xffef233c),
    'Azul': Color(0xff1864ff),
    'Amarillo': Color(0xffffc300),
  };
  final _marks = <_Mark>[];
  Color? _color = _colors['Rojo'];
  ui.Image? _image;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(widget.bytes),
        getTargetSize: (w, h) {
          final scale = math.min(1, 2560 / math.max(w, h));
          return ui.TargetImageSize(
            width: math.max(1, (w * scale).round()),
            height: math.max(1, (h * scale).round()),
          );
        },
      );
      try {
        final image = (await codec.getNextFrame()).image;
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() => _image = image);
      } finally {
        codec.dispose();
      }
    } on Object {
      if (mounted) {
        setState(
          () => _error =
              'No pudimos leer la imagen. Prueba con otra captura PNG o JPG.',
        );
      }
    }
  }

  Iterable<_Mark> get _drawn => _marks.where((m) => m.color != null);

  void _renumber() {
    var n = 0;
    for (final mark in _marks) {
      mark.number = mark.color == null ? 0 : ++n;
    }
  }

  @override
  void dispose() {
    for (final mark in _marks) {
      mark.note.dispose();
    }
    _image?.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final image = _image!.clone();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var size = Size(image.width.toDouble(), image.height.toDouble());
      while (mounted) {
        final recorder = ui.PictureRecorder();
        _Canvas(image, _marks).paint(Canvas(recorder), size);
        final picture = recorder.endRecording();
        try {
          final result = await picture.toImage(
            size.width.round(),
            size.height.round(),
          );
          try {
            final data = await result.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (data == null) throw StateError('PNG');
            if (!mounted) return;
            if (data.lengthInBytes <= 3000000) {
              Navigator.of(context).pop(
                CaptureResult(
                  data.buffer.asUint8List(
                    data.offsetInBytes,
                    data.lengthInBytes,
                  ),
                  [
                    for (final mark in _drawn)
                      if (mark.note.text.trim().isNotEmpty)
                        '${mark.number}. ${mark.note.text.trim()}',
                  ],
                ),
              );
              return;
            }
          } finally {
            result.dispose();
          }
        } finally {
          picture.dispose();
        }
        size = Size(
          math.max(1, (size.width * .75).floorToDouble()),
          math.max(1, (size.height * .75).floorToDouble()),
        );
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo aplicar la edición. Inténtalo de nuevo.';
        });
      }
    } finally {
      image.dispose();
    }
  }

  Widget _preview(ui.Image image) => LayoutBuilder(
    builder: (context, box) {
      final original = Size(image.width.toDouble(), image.height.toDouble());
      final size = applyBoxFit(
        BoxFit.contain,
        original,
        box.biggest,
      ).destination;
      final scale = original.width / size.width;
      Offset point(Offset p) => Offset(
        p.dx.clamp(0.0, size.width) * scale,
        p.dy.clamp(0.0, size.height) * scale,
      );
      return Center(
        child: MouseRegion(
          cursor: SystemMouseCursors.precise,
          child: GestureDetector(
            key: const ValueKey('capture-canvas'),
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (d) => setState(() {
              _marks.add(_Mark(point(d.localPosition), _color, 4 * scale));
              _renumber();
            }),
            onPanUpdate: (d) {
              if (_marks.isEmpty) return;
              setState(() => _marks.last.points.add(point(d.localPosition)));
            },
            child: CustomPaint(size: size, painter: _Canvas(image, _marks)),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 850),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Editar captura',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Deshacer',
                    onPressed: _marks.isEmpty || _saving
                        ? null
                        : () => setState(() {
                            _marks.removeLast().note.dispose();
                            _renumber();
                          }),
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  IconButton(
                    tooltip: 'Cancelar',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in _colors.entries)
                      IconButton(
                        tooltip: 'Dibujar en ${entry.key.toLowerCase()}',
                        onPressed: () => setState(() => _color = entry.value),
                        icon: Icon(
                          _color == entry.value
                              ? Icons.check_circle
                              : Icons.circle,
                          color: entry.value,
                        ),
                      ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Ocultar datos'),
                      selected: _color == null,
                      onSelected: (selected) => setState(
                        () => _color = selected ? null : _colors['Rojo'],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ColoredBox(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: IgnorePointer(
                    ignoring: _saving,
                    child: image != null
                        ? _preview(image)
                        : Center(
                            child: _error == null
                                ? const CircularProgressIndicator()
                                : const Icon(Icons.broken_image_outlined),
                          ),
                  ),
                ),
              ),
              if (_drawn.isNotEmpty) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final mark in _drawn)
                        Padding(
                          key: ObjectKey(mark),
                          padding: const EdgeInsets.only(bottom: 6),
                          child: TextField(
                            controller: mark.note,
                            enabled: !_saving,
                            maxLength: 300,
                            decoration: InputDecoration(
                              isDense: true,
                              counterText: '',
                              border: const OutlineInputBorder(),
                              labelText: 'Nota de la marca ${mark.number}',
                              hintText: '¿Qué ocurre aquí?',
                              prefixIcon: Icon(
                                Icons.circle,
                                size: 14,
                                color: mark.color,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _error ??
                          (_color == null
                              ? 'Arrastra para cubrir datos con un bloque negro.'
                              : 'Dibuja sobre la imagen y escribe una nota por marca. Oculta los datos privados antes de aplicar.'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: image == null || _saving ? null : _apply,
                    child: Text(_saving ? 'Aplicando…' : 'Aplicar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Canvas extends CustomPainter {
  _Canvas(this.image, this.marks);
  final ui.Image image;
  final List<_Mark> marks;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / image.width, size.height / image.height);
    canvas.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
    for (final mark in marks) {
      final points = mark.points;
      final color = mark.color;
      if (color == null) {
        canvas.drawRect(
          Rect.fromPoints(points.first, points.last).inflate(1),
          Paint()
            ..color = Colors.black
            ..isAntiAlias = false,
        );
      } else {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = mark.width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
        _badge(canvas, points.first, mark.width * 3, color, mark.number);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Canvas oldDelegate) => true;
}

void _badge(Canvas canvas, Offset at, double radius, Color color, int number) {
  final center = at + Offset(radius * .6, -radius * .6);
  canvas.drawCircle(center, radius, Paint()..color = color);
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .12,
  );
  final text = TextPainter(
    text: TextSpan(
      text: '$number',
      style: TextStyle(
        color: color == const Color(0xffffc300) ? Colors.black : Colors.white,
        fontSize: radius * 1.3,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  text.dispose();
}
