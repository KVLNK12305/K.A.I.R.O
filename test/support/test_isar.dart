import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:isar_community/isar.dart';

/// Opens a real Isar database in a temp directory, using the library shipped with
/// isar_community_flutter_libs so tests need no download.
Future<Isar> openTestIsar(List<CollectionSchema<dynamic>> schemas) async {
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final package = (config['packages'] as List).firstWhere((p) => p['name'] == 'isar_community_flutter_libs');
  final root = Uri.parse(package['rootUri'] as String).toFilePath();
  final lib = Platform.isMacOS ? '$root/macos/libisar.dylib' : '$root/linux/libisar.so';
  await Isar.initializeIsarCore(libraries: {Abi.current(): lib});

  final dir = Directory.systemTemp.createTempSync('kairo_test');
  return Isar.open(schemas, directory: dir.path, name: dir.path.split('/').last, inspector: false);
}
