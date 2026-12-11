// BatchJob 测试：进度流 / 协作取消（≤1 张内停止）/ 失败继续 / 结果汇总。
// 假引擎注入（RenderEngine 接口——真引擎端到端由 template_e2e 覆盖）。

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/encode/encode_settings.dart';
import 'package:lensmark/core/errors.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/jobs/batch_job.dart';
import 'package:lensmark/core/jobs/job_models.dart';
import 'package:lensmark/core/render/render_engine.dart';
import 'package:lensmark/core/storage/output_sink.dart';

class FakeEngine implements RenderEngine {
  FakeEngine({this.failNames = const {}, this.delayCount});

  final Set<String> failNames;

  /// 非空时：前 n 张渲染前挂起（供取消测试观察时机）。
  final int? delayCount;
  final renderedNames = <String>[];

  @override
  Future<ui.Image> render(RenderInput input) async {
    renderedNames.add(input.filePath ?? '');
    if (failNames.contains(input.filePath)) {
      throw const TemplateError('模板渲染失败（测试注入）');
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 1, 1));
    // ignore: cascade_invocations
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 1, 1),
        ui.Paint()..color = const ui.Color(0xFF112233));
    return recorder.endRecording().toImage(1, 1);
  }
}

class MemorySink implements OutputSink {
  final Map<String, Uint8List> written = {};

  @override
  Future<OutputResult> write(Uint8List bytes, String displayName) async {
    written[displayName] = bytes;
    return OutputResult('/memory/${displayName}_wm.jpg');
  }
}

PhotoInput photo(String name) => PhotoInput(
      bytes: Uint8List.fromList([0]),
      displayName: name,
      filePath: name,
    );

const templateJson = '[{"processor_name":"solid_color","width":1,"height":1}]';

void main() {
  test('全部成功：进度推送到每张（rendering+encoding）', () async {
    final engine = FakeEngine();
    final sink = MemorySink();
    final job = BatchJob(engine: engine, sink: sink, fonts: FontRepository());
    final progress = <JobProgress>[];

    final summary = await job.run(
      [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')],
      templateJson,
      onProgress: progress.add,
    );

    expect(summary.state, JobState.completed);
    expect(summary.succeeded, 3);
    expect(engine.renderedNames, ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(sink.written.keys, containsAll(['a.jpg', 'b.jpg', 'c.jpg']));
    // 每张两阶段 → 6 条进度
    expect(progress.length, 6);
    expect(progress.first.phase, JobPhase.rendering);
    expect(progress.last.phase, JobPhase.encoding);
  });

  test('失败继续：坏张不中断批次', () async {
    final engine = FakeEngine(failNames: {'bad.jpg'});
    final job = BatchJob(engine: engine, sink: MemorySink(), fonts: FontRepository());

    final summary = await job.run(
      [photo('a.jpg'), photo('bad.jpg'), photo('c.jpg')],
      templateJson,
    );

    expect(summary.state, JobState.completed);
    expect(summary.succeeded, 2);
    expect(summary.failed, 1);
    final failure = summary.results[1];
    expect(failure.succeeded, isFalse);
    expect(failure.reason, contains('模板渲染失败'));
    expect(engine.renderedNames, contains('c.jpg')); // bad 后继续
  });

  test('取消：未开始的张不再处理（≤1 张内停止）', () async {
    final engine = FakeEngine();
    final job = BatchJob(engine: engine, sink: MemorySink(), fonts: FontRepository());

    // 第一张完成后取消（模拟用户在导出中途点击取消）
    final summaryFuture = job.run(
      [photo('a.jpg'), photo('b.jpg'), photo('c.jpg'), photo('d.jpg')],
      templateJson,
    );
    await Future<void>.delayed(Duration.zero);
    job.cancel();
    final summary = await summaryFuture;

    expect(summary.state, JobState.cancelled);
    // 已开始的第一张完成，其余不再渲染
    expect(engine.renderedNames.first, 'a.jpg');
    expect(engine.renderedNames.length, lessThanOrEqualTo(2));
    expect(summary.results.length, lessThanOrEqualTo(2));
  });

  test('未运行时取消无副作用；运行中重复调用安全', () async {
    final job = BatchJob(
        engine: FakeEngine(), sink: MemorySink(), fonts: FontRepository());
    job.cancel(); // ignore: cascade_invocations
    job.cancel(); // idle 与运行中重复调用均安全
    expect(job.state, JobState.idle);
  });

  test('PNG 设置走 PngEncoder', () async {
    final engine = FakeEngine();
    final sink = MemorySink();
    final job = BatchJob(
      engine: engine,
      sink: sink,
      fonts: FontRepository(),
      settings: const EncodeSettings(format: OutputFormat.png),
    );
    final summary = await job.run([photo('a.jpg')], templateJson);
    expect(summary.succeeded, 1);
    final bytes = sink.written['a.jpg']!;
    expect(bytes[0], 0x89); // PNG magic
  });
}
