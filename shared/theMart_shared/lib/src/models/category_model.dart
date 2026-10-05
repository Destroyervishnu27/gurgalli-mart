class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.parentId,
    this.bannerImage,
  });

  factory CategoryModel.fromMap(String id, Map<String, dynamic> map) =>
      CategoryModel(
        id: id,
        name: map['name'] as String? ?? '',
        parentId: map['parentId'] as String?,
        bannerImage: map['bannerImage'] as String?,
      );

  final String id;
  final String name;

  /// Null for a top-level category; otherwise the parent category's id.
  final String? parentId;
  final String? bannerImage;

  bool get isTopLevel => parentId == null;

  Map<String, dynamic> toMap() => {
    'name': name,
    'parentId': parentId,
    'bannerImage': bannerImage,
  };
}
