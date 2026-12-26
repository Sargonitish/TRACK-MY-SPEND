import 'package:material_ui/material_ui.dart';

/// Maps persisted string icon keys to compile-time const Material Icons
/// so Flutter release builds can safely tree-shake unused icons.
const Map<String, IconData> kCategoryIcons = <String, IconData>{
  'shopping_bag': Icons.shopping_bag_outlined,
  'school': Icons.school_outlined,
  'restaurant': Icons.restaurant_outlined,
  'directions_car': Icons.directions_car_outlined,
  'receipt_long': Icons.receipt_long_outlined,
  'favorite': Icons.favorite_border,
  'category': Icons.category_outlined,
  'local_cafe': Icons.local_cafe_outlined,
  'local_grocery_store': Icons.local_grocery_store_outlined,
  'movie': Icons.movie_outlined,
  'home': Icons.home_outlined,
  'bolt': Icons.bolt_outlined,
  'phone_android': Icons.phone_android_outlined,
  'fitness_center': Icons.fitness_center_outlined,
  'flight': Icons.flight_outlined,
  'card_giftcard': Icons.card_giftcard_outlined,
  'pets': Icons.pets_outlined,
  'work': Icons.work_outline,
  'savings': Icons.savings_outlined,
  'build': Icons.build_outlined,
};

IconData categoryIconForKey(String key) {
  return kCategoryIcons[key] ?? Icons.category_outlined;
}
