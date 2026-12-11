// PipelineExecutor 执行语义测试（02 §4.1 / core.py:293-329 复刻验证）。
// 用「尺寸即身份」的假图像与记录型处理器验证 buffer 语义：
// 继承 / select / merger 收集 / 越界错误 / 最终输出。

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/errors.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/pipeline/pipeline_executor.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

/// 记录型假处理器：返回固定尺寸图并记录每次收到的 buffer。
class RecordingProcessor extends Processor {
  RecordingProcessor(
    this._name, {
    bool merger = false,
    this.outputSize = const (7, 7),
  }) : _merger = merger; // ignore: prefer_initializing_formals

  final String _name;
  final bool _merger;
  final (int, int) outputSize;
  final received = <List<ui.Image>>[];

  @override
  String get name => _name;

  @override
  bool get isMerger => _merger;

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    received.add(buffer);
    return [await renderToImage(outputSize.$1, outputSize.$2, (_) {})];
  }
}

/// 透传处理器（非 merger）：记录 buffer 并原样返回（模拟 resize 等）。
class PassthroughProcessor extends RecordingProcessor {
  PassthroughProcessor(super.name);

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    received.add(buffer);
    return buffer;
  }
}

Future<ui.Image> taggedImage(int size) =>
    renderToImage(size, size, (canvas) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
        ui.Paint()..color = const ui.Color(0xFF3366AA),
      );
    });

RenderRequest request() => RenderRequest(
      exif: const {},
      imageResolver: (_) async => null,
      fonts: FontRepository(),
    );

void main() {
  test('filter 无 select：继承上一节点输出（非初始输入）', () async {
    final step1 = RecordingProcessor('step1', outputSize: const (11, 11));
    final step2 = PassthroughProcessor('step2');
    final result = await _run(
      [step1, step2],
      [
        {'processor_name': 'step1'},
        {'processor_name': 'step2'},
      ],
      input: await taggedImage(10),
    );
    expect(result.width, 11); // 最后输出 = step1 的输出（step2 透传）
    expect(step2.received.single.single.width, 11);
    expect(step1.received.single.single.width, 10); // 首节点拿输入图
  });

  test('select 引用 all_buffer 下标并 flatten', () async {
    final gen1 = RecordingProcessor('gen1', outputSize: const (21, 21));
    final gen2 = RecordingProcessor('gen2', outputSize: const (22, 22));
    final pick = PassthroughProcessor('pick');
    await _run(
      [gen1, gen2, pick],
      [
        {'processor_name': 'gen1'},
        {'processor_name': 'gen2'},
        {'processor_name': 'pick', 'select': '[0,2]'},
      ],
      input: await taggedImage(20),
    );
    // all_buffer: 0=输入(20), 1=gen1(21), 2=gen2(22)；select [0,2] → [20, 22]
    final widths = [for (final img in pick.received.single) img.width];
    expect(widths, [20, 22]);
  });

  test('merger 收集自上一个 merger 之后（含输入）的全部输出', () async {
    final a = RecordingProcessor('a', outputSize: const (31, 31));
    final b = RecordingProcessor('b', outputSize: const (32, 32));
    final merge = RecordingProcessor('merge', merger: true);
    await _run(
      [a, b, merge],
      [
        {'processor_name': 'a'},
        {'processor_name': 'b'},
        {'processor_name': 'merge'},
      ],
      input: await taggedImage(30),
    );
    // 无 select 的 merger：all_buffer[0..2] 全部（输入30 + a31 + b32）
    final widths = [for (final img in merge.received.single) img.width];
    expect(widths, [30, 31, 32]);
  });

  test('第二个 merger 只收集上一个 merger 之后的段', () async {
    final a = RecordingProcessor('a', outputSize: const (41, 41));
    final m1 = RecordingProcessor('m1',
        merger: true, outputSize: const (45, 45));
    final b = RecordingProcessor('b', outputSize: const (42, 42));
    final m2 = RecordingProcessor('m2', merger: true);
    await _run(
      [a, m1, b, m2],
      [
        {'processor_name': 'a'},
        {'processor_name': 'm1'},
        {'processor_name': 'b'},
        {'processor_name': 'm2'},
      ],
      input: await taggedImage(40),
    );
    // m2 收集：m1 的输出(idx1) + b 的输出(idx2)——输入(0)与 a(1)被 m1 消费过
    final widths = [for (final img in m2.received.single) img.width];
    expect(widths, [45, 42]);
  });

  test('select 越界抛 TemplateError', () async {
    final a = RecordingProcessor('a', outputSize: const (51, 51));
    await expectLater(
      _run(
        [a],
        [
          {'processor_name': 'a'},
          {'processor_name': 'a', 'select': '[9]'},
        ],
        input: await taggedImage(50),
      ),
      throwsA(isA<TemplateError>()),
    );
  });

  test('未知 processor 抛 TemplateError', () async {
    await expectLater(
      _run(
        [],
        [
          {'processor_name': 'nope'},
        ],
      ),
      throwsA(isA<TemplateError>()),
    );
  });
}

Future<ui.Image> _run(
  List<Processor> processors,
  List<Map<String, Object?>> nodes, {
  ui.Image? input,
}) {
  final executor = PipelineExecutor(ProcessorRegistry(processors));
  final template = Template([for (final n in nodes) ProcessorNode(n)]);
  return executor.run(template, request(), inputImage: input);
}
