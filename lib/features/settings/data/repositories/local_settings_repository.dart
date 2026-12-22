import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/models/entities.dart';

const defaults = AppSettings(
  appearance: 'Dark',
  textScale: 1,
  receipts: true,
  lastSeen: true,
  notifications: true,
  previews: true,
  failSend: false,
);

abstract interface class SettingsRepository {
  AppSettings load();
  Future<void> save(AppSettings settings);
}

class LocalSettingsRepository implements SettingsRepository {
  LocalSettingsRepository(this.preferences);
  final SharedPreferences preferences;
  @override
  AppSettings load() {
    final raw = preferences.getString('appearance-settings');
    return raw == null
        ? defaults
        : AppSettings.fromJson({
            ...defaults.toJson(),
            ...jsonDecode(raw) as Json,
          });
  }

  @override
  Future<void> save(AppSettings settings) async {
    await preferences.setString(
      'appearance-settings',
      jsonEncode(settings.toJson()),
    );
  }
}
