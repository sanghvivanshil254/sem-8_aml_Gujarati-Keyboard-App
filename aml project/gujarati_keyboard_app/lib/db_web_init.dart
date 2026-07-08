// Web-only SQLite factory initialization
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

void initDatabase() {
  databaseFactory = databaseFactoryFfiWeb;
}
