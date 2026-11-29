import 'package:flutter/material.dart';

/// A genre as defined in Nupe Studio (`GET /api/genres`).
class GenreModel {
  final String id;
  final String name;
  final String description;

  /// Hex colour from the backend, e.g. `#8B7CF6`.
  final String? colorHex;

  /// Lucide icon name from the backend, e.g. `music`, `drum`.
  final String? icon;

  const GenreModel({
    required this.id,
    required this.name,
    this.description = '',
    this.colorHex,
    this.icon,
  });

  factory GenreModel.fromJson(Map<String, dynamic> json) => GenreModel(
        id: json['id'].toString(),
        name: (json['name'] as String?)?.trim() ?? 'Genre',
        description: (json['description'] as String?) ?? '',
        colorHex: json['color'] as String?,
        icon: json['icon'] as String?,
      );

  Color? get color {
    final hex = colorHex?.replaceFirst('#', '');
    if (hex == null || hex.length != 6) return null;
    final value = int.tryParse(hex, radix: 16);
    return value == null ? null : Color(0xFF000000 | value);
  }
}
