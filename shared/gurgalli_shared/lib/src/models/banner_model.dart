import 'model_utils.dart';

/// A promotional banner on the Home screen: `banners/{id}`, managed by the
/// admin.
class BannerModel {
  const BannerModel({
    required this.id,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.order = 0,
    this.active = true,
  });

  factory BannerModel.fromMap(String id, Map<String, dynamic> map) =>
      BannerModel(
        id: id,
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        imageUrl: map['imageUrl'] as String?,
        order: toInt(map['order']),
        active: map['active'] as bool? ?? false,
      );

  final String id;
  final String title;
  final String? subtitle;

  /// Artwork for the banner; without it the title is shown on a plain card.
  final String? imageUrl;

  /// Lower numbers are shown first.
  final int order;
  final bool active;

  Map<String, dynamic> toMap() => {
    'title': title,
    'subtitle': subtitle,
    'imageUrl': imageUrl,
    'order': order,
    'active': active,
  };
}
