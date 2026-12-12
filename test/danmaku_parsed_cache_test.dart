import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nipaplay/services/danmaku_cache_manager.dart';
import 'package:nipaplay/utils/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parsed danmaku sidecar round-trips and invalidates with raw cache',
      () async {
    final root = await Directory.systemTemp.createTemp('danmaku-parsed-');
    StorageService.debugAppStorageDirectoryOverride = root;
    addTearDown(() async {
      StorageService.debugAppStorageDirectoryOverride = null;
      await root.delete(recursive: true);
    });

    final comments = List.generate(
        5, (i) => {'time': i, 'content': 'line $i', 'type': 1, 'color': 0});
    await DanmakuCacheManager.saveDanmakuToCache('ep1', 20000, comments);

    // Miss before a parsed sidecar is written.
    expect(await DanmakuCacheManager.getParsedDanmakuFromCache('ep1'), isNull);

    final parsed = comments
        .map((c) => <String, dynamic>{
              'time': (c['time'] as int).toDouble(),
              'content': c['content'],
              'type': 'scroll',
              'color': 'rgb(255,255,255)',
            })
        .toList();
    await DanmakuCacheManager.saveParsedDanmakuToCache('ep1', 20000, parsed);

    final loaded = await DanmakuCacheManager.getParsedDanmakuFromCache('ep1');
    expect(loaded, isNotNull);
    expect(loaded!.length, 5);
    expect(loaded.first['content'], 'line 0');
    expect(loaded.first['type'], 'scroll');

    // Refreshing the raw cache invalidates the parsed sidecar (generation tie).
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await DanmakuCacheManager.saveDanmakuToCache(
        'ep1', 20000, comments.reversed.toList());
    expect(await DanmakuCacheManager.getParsedDanmakuFromCache('ep1'), isNull);

    // clearAllCache removes both raw payload and parsed sidecar.
    await DanmakuCacheManager.saveParsedDanmakuToCache('ep1', 20000, parsed);
    final dir = Directory('${root.path}/cache/danmaku');
    expect(await File('${dir.path}/danmaku_parsed_ep1.json').exists(), isTrue);
    await DanmakuCacheManager.clearAllCache();
    expect(await File('${dir.path}/danmaku_parsed_ep1.json').exists(), isFalse);
    expect(await dir.list().length, 0);
  });
}
