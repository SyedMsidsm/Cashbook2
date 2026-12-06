import 'dart:convert';

import 'package:flutter/services.dart';

/// The home screen widgets; Android's side is in widgets/.
class WidgetLink {
  const WidgetLink();

  static const channel = MethodChannel('cashbook/widgets');

  /// Hands the widgets their figures and has them drawn again.
  Future<void> update(Map<String, Object> data) =>
      channel.invokeMethod('update', jsonEncode(data));

  /// Every widget he can add: id, title and what it shows. Empty off a phone.
  Future<List<({String id, String title, String about})>> list() async {
    try {
      final all = await channel.invokeListMethod<Map>('list') ?? [];
      return [
        for (final w in all)
          (
            id: w['id'] as String,
            title: w['title'] as String,
            about: w['about'] as String,
          ),
      ];
    } on MissingPluginException {
      return [];
    }
  }

  /// Asks the phone to put this widget on the home screen. False if the
  /// phone's home screen cannot do that.
  Future<bool> add(String id) async {
    try {
      return await channel.invokeMethod<bool>('add', id) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Shows a notification now, if that kind is on (and, for the ones that only
  /// matter when he has left the app, if he has).
  Future<void> notice(String kind, String title, String text) async {
    try {
      await channel.invokeMethod('notice', [kind, title, text]);
    } on MissingPluginException {
      // Not on a phone.
    }
  }

  /// Asks the phone's permission to show notifications, once one is turned on.
  Future<void> askNotices() async {
    try {
      await channel.invokeMethod('askNotices');
    } on MissingPluginException {
      // Not on a phone.
    }
  }

  /// What was tapped on a widget since this was last asked: "income",
  /// "expense", "search" and so on. Null if nothing was.
  Future<String?> takeTap() async {
    try {
      return await channel.invokeMethod<String>('takeTap');
    } on MissingPluginException {
      return null; // Not on a phone.
    }
  }
}
