import 'engine.dart';
import 'storage.dart';

/// Wadah objek global yang dioper ke semua layar.
class AppScope {
  const AppScope(this.lib, this.engine);
  final Library lib;
  final StageEngine engine;
}
