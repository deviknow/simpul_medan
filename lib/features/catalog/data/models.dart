class Product {
  final String id, name, storeName;
  final int price, stock, sold;
  final double rating;
  final String? imageUrl;

  Product({
    required this.id,
    required this.name,
    required this.storeName,
    required this.price,
    required this.stock,
    required this.sold,
    required this.rating,
    this.imageUrl,
  });

  factory Product.fromMap(Map<String, dynamic> m) {
    final imgs = List<Map<String, dynamic>>.from(m['product_images'] ?? []);
    imgs.sort(
        (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int));
    return Product(
      id: m['id'],
      name: m['name'],
      storeName: m['stores']?['name'] ?? '',
      price: m['price'],
      stock: m['stock'],
      sold: m['sold_count'],
      rating: (m['rating_avg'] as num).toDouble(),
      imageUrl: imgs.isEmpty ? null : imgs.first['url'],
    );
  }
}