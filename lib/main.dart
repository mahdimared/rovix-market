import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'backend/rovix_backend.dart';
import 'auth_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://ifsaoiyaxbkhkrpwcpqn.supabase.co',
    publishableKey: 'sb_publishable_Qn2QPDiDD210v3JJLlQAcw_OXmqttpS',
  );
  runApp(const RovixApp());
}

const black = Color(0xFF080808);
const panel = Color(0xFF191919);
const gold = Color(0xFFD9B66B);
const cream = Color(0xFFF3E6C9);

class RovixApp extends StatelessWidget {
  const RovixApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ROVIX',
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: black,
      colorScheme: ColorScheme.fromSeed(seedColor: gold, brightness: Brightness.dark),
    ),
    home: const RovixHome(),
  );
}

class Product {
  const Product(this.name, this.category, this.price, this.oldPrice, this.image, this.rating, {this.id, this.description = '', this.stock = 0});
  final String name, category, image, rating, description;
  final int price, oldPrice, stock;
  final String? id;
}

class RovixHome extends StatefulWidget {
  const RovixHome({super.key});
  @override
  State<RovixHome> createState() => _RovixHomeState();
}

class _RovixHomeState extends State<RovixHome> {
  int tab = 0;
  String category = 'الكل';
  String search = '';
  final Map<int, int> cart = {};
  final Set<int> favourites = {};
  bool _checkingOut = false;
  Future<List<Map<String, dynamic>>>? _ordersFuture;
  List<Product> _activeProducts = [];
  List<String> categories = ['الكل'];
  bool _loadingProducts = true;
  String? _productsError;
  String money(int value) => value.toString() + ' د.ع';

  @override
  void initState() {
    super.initState();
    _loadProductsFromSupabase();
    _loadCategoriesFromSupabase();
  }

  Future<void> _loadCategoriesFromSupabase() async {
    try {
      final rows = await RovixBackend.instance.getCategories();
      if (!mounted) return;
      setState(() {
        categories = ['الكل', ...rows
            .map((row) => (row['name'] ?? '').toString())
            .where((name) => name.isNotEmpty)];
      });
    } catch (error) {
      debugPrint('ROVIX categories could not be loaded: $error');
    }
  }

  Future<void> _loadProductsFromSupabase() async {
    if (mounted) {
      setState(() {
        _loadingProducts = true;
        _productsError = null;
      });
    }
    try {
      final rows = await RovixBackend.instance.getProducts();
      if (rows.isEmpty) {
        if (!mounted) return;
        setState(() {
          _activeProducts = [];
          _loadingProducts = false;
          cart.clear();
          favourites.clear();
        });
        return;
      }
      final loaded = rows.map((row) {
        final categoryData = row['categories'];
        final categoryName = categoryData is Map
            ? (categoryData['name'] ?? 'عام').toString()
            : 'عام';
        final price = (row['price'] as num?)?.round() ?? 0;
        return Product(
          (row['name'] ?? '').toString(),
          categoryName,
          price,
          price,
          (row['image_url'] ?? '').toString(),
          'جديد',
          id: row['id']?.toString(),
          description: (row['description'] ?? '').toString(),
          stock: (row['stock'] as num?)?.toInt() ?? 0,
        );
      }).toList();
      if (!mounted) return;
      setState(() {
        _activeProducts = loaded;
        _loadingProducts = false;
        // Product list indices can change after a refresh; clear index-based
        // local selections so cart/favourites never point at the wrong item.
        cart.clear();
        favourites.clear();
      });
    } catch (error) {
      debugPrint('ROVIX products could not be loaded: $error');
      if (!mounted) return;
      setState(() {
        _loadingProducts = false;
        _productsError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _activeProducts.asMap().entries.where((e) {
      final p = e.value;
      return (category == 'الكل' || p.category == category) &&
        (tab != 2 || favourites.contains(e.key)) &&
        (search.isEmpty || p.name.contains(search) || p.description.contains(search) || p.category.contains(search));
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: black,
          leading: IconButton(icon: const Icon(Icons.menu, color: gold), onPressed: _menu),
          title: const Text('ROVIX', style: TextStyle(color: gold, fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 4)),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'تحديث المتجر',
              onPressed: () async {
                await Future.wait([
                  _loadProductsFromSupabase(),
                  _loadCategoriesFromSupabase(),
                ]);
                if (mounted) _message('تم تحديث المنتجات والأقسام');
              },
              icon: const Icon(Icons.refresh, color: gold),
            ),
            IconButton(onPressed: () => setState(() => tab = 5), icon: Badge(
              isLabelVisible: cart.isNotEmpty, label: Text(cart.values.fold<int>(0, (a, b) => a + b).toString()),
              child: const Icon(Icons.shopping_bag_outlined, color: gold),
            )),
          ],
        ),
        body: _body(items),
        bottomNavigationBar: NavigationBar(
          backgroundColor: const Color(0xFF080808),
          indicatorColor: gold.withOpacity(.16),
          selectedIndex: tab == 2 ? 1 : tab == 5 ? 2 : tab == 3 ? 3 : 0,
          onDestinationSelected: (v) => setState(() {
            tab = [0, 2, 5, 3][v];
            category = 'الكل';
            if (tab == 6) _ordersFuture = RovixBackend.instance.getMyOrders();
          }),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: gold), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite, color: gold), label: 'المفضلة'),
            NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), selectedIcon: Icon(Icons.shopping_cart, color: gold), label: 'السلة'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: gold), label: 'حسابي'),
          ],
        ),
      ),
    );
  }

  Widget _body(List<MapEntry<int, Product>> items) {
    if (tab == 1) return _categories();
    if (tab == 3) return _account();
    if (tab == 4) return _seller();
    if (tab == 5) return _cart();
    if (tab == 6) return _orders();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          height: 218,
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: gold.withOpacity(.45))),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            if (_activeProducts.isNotEmpty && _activeProducts.first.image.isNotEmpty)
              Image.network(_activeProducts.first.image, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: black)),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.centerLeft, end: Alignment.centerRight,
              colors: [Color(0xEE050505), Color(0x99050505), Color(0x22050505)]))),
            Padding(padding: const EdgeInsets.all(20), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Text('أناقتك في كل مكان', style: TextStyle(color: gold, fontSize: 26, fontWeight: FontWeight.w900)),
                SizedBox(height: 8),
                Text('تسوّق بذكاء .. عِش الأناقة', style: TextStyle(color: Colors.white, fontSize: 15)),
                SizedBox(height: 16),
                Text('FASHION  •  STYLE  •  MORE', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 10)),
              ])),
            Positioned(bottom: 12, left: 16, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
              onPressed: () => setState(() { tab = 0; category = 'الكل'; }),
              child: const Text('تسوّق الآن', style: TextStyle(fontWeight: FontWeight.bold)),
            )),
          ]),
        ),
        const SizedBox(height: 17),
        TextField(
          onChanged: (v) => setState(() => search = v),
          decoration: InputDecoration(
            hintText: 'ابحث عن منتج...',
            prefixIcon: const Icon(Icons.search, color: gold),
            suffixIcon: search.isEmpty ? null : IconButton(
              tooltip: 'مسح البحث',
              onPressed: () => setState(() => search = ''),
              icon: const Icon(Icons.close, color: gold),
            ),
            filled: true, fillColor: panel,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: gold.withOpacity(.25))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: gold.withOpacity(.25))),
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          const Text('الأقسام', style: TextStyle(color: cream, fontSize: 18, fontWeight: FontWeight.bold)),
          const Spacer(),
          TextButton(onPressed: () => setState(() => tab = 1), child: const Text('عرض الكل', style: TextStyle(color: gold))),
        ]),
        SizedBox(
          height: 92,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: categories
                .where((name) => name != 'الكل')
                .map((name) => _category(name, _categoryIcon(name), _categoryImage(name)))
                .toList(),
          ),
        ),
        const SizedBox(height: 18),
        Text(tab == 2 ? 'المفضلة' : 'أحدث المنتجات', style: const TextStyle(color: cream, fontSize: 19, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        if (_loadingProducts && _activeProducts.isEmpty)
          const Padding(
            padding: EdgeInsets.all(35),
            child: Center(child: CircularProgressIndicator(color: gold)),
          )
        else if (_productsError != null && _activeProducts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const Text('تعذر تحميل المنتجات. تحقق من اتصال الإنترنت ثم أعد المحاولة.', textAlign: TextAlign.center),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _loadProductsFromSupabase,
                child: const Text('إعادة المحاولة'),
              ),
            ]),
          )
        else if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: Text('لا توجد منتجات في هذا القسم حالياً')),
          ),
        if (!_loadingProducts && _productsError == null && items.isNotEmpty)
          GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 14, childAspectRatio: .62),
            itemBuilder: (context, i) => _product(items[i].key, items[i].value),
          ),
      ],
    );
  }

  IconData _categoryIcon(String name) {
    final value = name.toLowerCase();
    if (value.contains('حذاء') || value.contains('أحذية')) return Icons.directions_run;
    if (value.contains('إكسسوار') || value.contains('ساعة')) return Icons.watch;
    if (value.contains('جاكيت')) return Icons.dry_cleaning;
    if (value.contains('ملابس') || value.contains('قميص')) return Icons.checkroom;
    return Icons.category_outlined;
  }

  String _categoryImage(String name) {
    for (final product in _activeProducts) {
      if (product.category == name && product.image.isNotEmpty) return product.image;
    }
    return '';
  }

  Widget _category(String name, IconData icon, String image) => GestureDetector(
    onTap: () => setState(() { category = name; tab = 0; }),
    child: SizedBox(
      width: 78,
      child: Column(children: [
        Container(
          width: 68, height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: panel,
            border: Border.all(color: gold, width: 1.2),
          ),
          clipBehavior: Clip.antiAlias,
          child: image.isNotEmpty
              ? Image.network(image, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Icon(icon, color: gold, size: 30))
              : Icon(icon, color: gold, size: 30),
        ),
        const SizedBox(height: 6),
        Text(name, textAlign: TextAlign.center, maxLines: 2,
          style: const TextStyle(fontSize: 10, color: cream, fontWeight: FontWeight.w600)),
      ]),
    ),
  );

  Widget _product(int id, Product p) => InkWell(
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(
      name: p.name, category: p.category, price: p.price, image: p.image,
      description: p.description, stock: p.stock,
      onAdd: (quantity) { if (mounted) setState(() => cart[id] = (cart[id] ?? 0) + quantity); },
    ))),
    child: Container(
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: gold.withOpacity(.3))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: Stack(fit: StackFit.expand, children: [
          p.image.isEmpty
            ? const ColoredBox(color: Color(0xFF292929), child: Icon(Icons.checkroom, size: 55, color: gold))
            : Image.network(p.image, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF292929), child: Icon(Icons.checkroom, size: 55, color: gold))),
          Positioned(top: 3, left: 3, child: IconButton(
            onPressed: () => setState(() => favourites.contains(id) ? favourites.remove(id) : favourites.add(id)),
            icon: Icon(favourites.contains(id) ? Icons.favorite : Icons.favorite_border, color: gold, size: 25))),
          Positioned(bottom: 7, right: 7, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: black.withOpacity(.75), borderRadius: BorderRadius.circular(10)),
            child: Text(p.category, style: const TextStyle(color: cream, fontSize: 10)))),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(9, 9, 9, 3), child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: cream, fontWeight: FontWeight.bold))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 9), child: Text(money(p.price),
          style: const TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 14))),
        Padding(padding: const EdgeInsets.all(8), child: SizedBox(height: 38, child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
          onPressed: p.stock > (cart[id] ?? 0) ? () => setState(() => cart[id] = (cart[id] ?? 0) + 1) : null,
          child: Text(p.stock <= 0 ? 'نفد المخزون' : (cart[id] ?? 0) >= p.stock ? 'اكتملت الكمية' : cart.containsKey(id) ? 'أُضيفت للسلة ✓' : 'أضف إلى السلة', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))))),
      ]),
    ),
  );

  Widget _categories() => GridView.builder(
    padding: const EdgeInsets.all(16),
    itemCount: categories.where((c) => c != 'الكل').length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .82),
    itemBuilder: (context, index) {
      final values = categories.where((c) => c != 'الكل').toList();
      final name = values[index];
      final image = _categoryImage(name);
      return InkWell(
        onTap: () => setState(() { category = name; tab = 0; }),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: gold.withOpacity(.4))),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            if (image.isNotEmpty) Image.network(image, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => ColoredBox(color: panel, child: Icon(_categoryIcon(name), color: gold, size: 55))),
            if (image.isEmpty) ColoredBox(color: panel, child: Icon(_categoryIcon(name), color: gold, size: 55)),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xF0000000)]))),
            Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.all(14),
              child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)))),
          ]),
        ),
      );
    },
  );

  Future<void> _checkout() async {
    if (RovixBackend.instance.currentUser == null) {
      _message('سجّل الدخول بحساب زبون أولاً لإتمام الطلب.');
      return;
    }
    if (cart.isEmpty || _checkingOut) return;
    final itemCount = cart.values.fold<int>(0, (sum, quantity) => sum + quantity);
    final orderTotal = cart.entries.fold<int>(
      0,
      (sum, entry) => sum + _activeProducts[entry.key].price * entry.value,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('تأكيد الطلب', style: TextStyle(color: gold)),
        content: Text(
          'عدد القطع: $itemCount\\nإجمالي المنتجات: ${money(orderTotal)}\\n\\nهل تريد تسجيل الطلب الآن؟',
          style: const TextStyle(color: cream, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('مراجعة السلة'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final items = cart.entries.map((entry) {
        final product = _activeProducts[entry.key];
        if (product.id == null) {
          throw StateError('بعض المنتجات المعروضة تجريبية. حدّث قائمة المنتجات وحاول مجدداً.');
        }
        return {'product_id': product.id, 'quantity': entry.value};
      }).toList();
      setState(() => _checkingOut = true);
      final orderId = await RovixBackend.instance.createOrder(items);
      if (!mounted) return;
      // The order is already stored; clear the cart before opening the gateway
      // so a failed external hand-off cannot accidentally create a duplicate order.
      setState(() => cart.clear());
      try {
        final paymentUrl = await RovixBackend.instance.createQiCardPayment(orderId);
        final opened = await launchUrl(
          Uri.parse(paymentUrl),
          mode: LaunchMode.externalApplication,
        );
        if (!mounted) return;
        if (opened) {
          _message('تم إنشاء الطلب. أكمل الدفع في صفحة QiCard. رقم الطلب: $orderId');
        } else {
          _message('تم إنشاء الطلب لكن تعذر فتح صفحة الدفع. رقم الطلب: $orderId');
        }
      } catch (paymentError) {
        if (mounted) {
          _message('تم تسجيل الطلب، لكن الدفع غير متاح حالياً. رقم الطلب: $orderId');
        }
      }
    } catch (e) {
      if (mounted) _message('تعذر إتمام الطلب: $e');
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  Widget _cart() {
    final entries = cart.entries.toList();
    final total = entries.fold<int>(
      0,
      (sum, entry) => sum + _activeProducts[entry.key].price * entry.value,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'سلة المشتريات',
                style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.bold),
              ),
            ),
            Text('${entries.fold<int>(0, (sum, entry) => sum + entry.value)} قطعة',
                style: const TextStyle(color: cream)),
          ],
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: gold.withOpacity(.25)),
            ),
            child: const Column(
              children: [
                Icon(Icons.shopping_bag_outlined, color: gold, size: 48),
                SizedBox(height: 10),
                Text('سلتك فارغة حالياً', style: TextStyle(color: cream)),
                SizedBox(height: 5),
                Text('اختر منتجاتك لتظهر هنا', style: TextStyle(color: Colors.white54)),
              ],
            ),
          ),
        ...entries.map((entry) {
          final id = entry.key;
          final product = _activeProducts[id];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold.withOpacity(.22)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    height: 84,
                    child: product.image.isEmpty
                        ? const ColoredBox(
                            color: black,
                            child: Icon(Icons.checkroom, color: gold, size: 32),
                          )
                        : Image.network(
                            product.image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: black,
                              child: Icon(Icons.checkroom, color: gold, size: 32),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(money(product.price),
                          style: const TextStyle(color: gold, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _quantityButton(
                            icon: Icons.remove,
                            onTap: () => setState(() {
                              if (entry.value <= 1) {
                                cart.remove(id);
                              } else {
                                cart[id] = entry.value - 1;
                              }
                            }),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            child: Text(entry.value.toString(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                          _quantityButton(
                            icon: Icons.add,
                            onTap: () { if (entry.value < product.stock) setState(() => cart[id] = entry.value + 1); },
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'حذف المنتج',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => cart.remove(id)),
                            icon: const Icon(Icons.delete_outline, color: Colors.white54),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withOpacity(.3)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Text('المجموع الفرعي', style: TextStyle(color: cream)),
                  const Spacer(),
                  Text(money(total), style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Text('التوصيل', style: TextStyle(color: cream)),
                  Spacer(),
                  Text('يُحدد لاحقاً', style: TextStyle(color: Colors.white54)),
                ],
              ),
              const Divider(color: gold, height: 22),
              Row(
                children: [
                  const Text('الإجمالي', style: TextStyle(color: cream, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text(money(total), style: const TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: cart.isEmpty || _checkingOut ? null : _checkout,
                  child: _checkingOut
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: black),
                        )
                      : const Text('متابعة وإتمام الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quantityButton({required IconData icon, required VoidCallback onTap}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: gold.withOpacity(.6)),
          ),
          child: Icon(icon, color: gold, size: 17),
        ),
      );

  Widget _orders() {
    final user = RovixBackend.instance.currentUser;
    if (user == null) {
      return const Center(child: Text('سجّل الدخول لعرض طلباتك'));
    }
    _ordersFuture ??= RovixBackend.instance.getMyOrders();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _ordersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: gold));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('تعذر تحميل الطلبات: ${snapshot.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _ordersFuture = RovixBackend.instance.getMyOrders()),
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          );
        }
        final orders = snapshot.data ?? [];
        return RefreshIndicator(
          color: gold,
          backgroundColor: panel,
          onRefresh: () async {
            final refreshed = RovixBackend.instance.getMyOrders();
            setState(() => _ordersFuture = refreshed);
            await refreshed;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const Expanded(child: Text('طلباتي', style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.bold))),
                  IconButton(
                    tooltip: 'تحديث الطلبات',
                    onPressed: () => setState(() => _ordersFuture = RovixBackend.instance.getMyOrders()),
                    icon: const Icon(Icons.refresh, color: gold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: Text('لا توجد طلبات حتى الآن')),
                ),
            ...orders.map((order) {
              final status = (order['status'] ?? '').toString();
              final id = (order['id'] ?? '').toString();
              final total = (order['total_amount'] as num?)?.round() ?? 0;
              final createdAt = DateTime.tryParse((order['created_at'] ?? '').toString())?.toLocal();
              final dateLabel = createdAt == null
                  ? ''
                  : '${createdAt.year}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.day.toString().padLeft(2, '0')}';
              final statusLabel = switch (status) {
                'pending' => 'بانتظار المعالجة',
                'confirmed' => 'تم التأكيد',
                'processing' => 'قيد التجهيز',
                'shipped' => 'تم الشحن',
                'delivered' => 'تم التسليم',
                'cancelled' => 'ملغي',
                _ => status.isEmpty ? 'غير محدد' : status,
              };
              final canCancel = status == 'pending';
              return Card(
                color: panel,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('طلب رقم: $id', style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text('المجموع: ${money(total)}'),
                      Text('الحالة: $statusLabel', style: const TextStyle(color: gold)),
                      if (dateLabel.isNotEmpty)
                        Text('تاريخ الطلب: $dateLabel', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      if (canCancel) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: gold, side: const BorderSide(color: gold)),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  backgroundColor: panel,
                                  title: const Text('إلغاء الطلب'),
                                  content: const Text('هل تريد إلغاء هذا الطلب وإعادة الكمية إلى المخزون؟'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('رجوع')),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
                                      onPressed: () => Navigator.pop(dialogContext, true),
                                      child: const Text('إلغاء الطلب'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm != true) return;
                              try {
                                await RovixBackend.instance.cancelOrder(id);
                                if (!mounted) return;
                                setState(() => _ordersFuture = RovixBackend.instance.getMyOrders());
                                _message('تم إلغاء الطلب وإعادة الكمية للمخزون');
                              } catch (e) {
                                if (mounted) _message('تعذر إلغاء الطلب: $e');
                              }
                            },
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('إلغاء الطلب'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
            ],
          ),
        );
      },
    );
  }

  Widget _account() {
    final user = RovixBackend.instance.currentUser;
    final metadata = user?.userMetadata ?? <String, dynamic>{};
    final displayName = (metadata['full_name'] ?? '').toString().trim();
    final phone = (metadata['phone'] ?? '').toString().trim();
    return ListView(padding: const EdgeInsets.all(18), children: [
      const SizedBox(height: 18),
      const CircleAvatar(radius: 43, backgroundColor: panel, child: Icon(Icons.person, color: gold, size: 48)),
      const SizedBox(height: 12),
      const Center(child: Text('حسابي', style: TextStyle(color: gold, fontSize: 24, fontWeight: FontWeight.bold))),
      const SizedBox(height: 8),
      Center(child: Text(displayName.isEmpty ? (user?.email ?? 'زائر ROVIX') : displayName, style: const TextStyle(color: cream, fontSize: 17, fontWeight: FontWeight.bold))),
      if (user?.email != null) Center(child: Text(user!.email!, style: const TextStyle(color: Colors.white70))),
      if (phone.isNotEmpty) Center(child: Text(phone, style: const TextStyle(color: Colors.white54, fontSize: 12))),
      const SizedBox(height: 22),
      if (user == null) ...[
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
            onPressed: () async {
              final result = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const RovixAuthScreen(initialRegister: true)));
              if (result == true && mounted) {
                setState(() {});
                _loadProductsFromSupabase();
              }
            },
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('إنشاء حساب جديد', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: gold,
            side: const BorderSide(color: gold),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () async {
            final result = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const RovixAuthScreen()));
            if (result == true && mounted) {
              setState(() {});
              _loadProductsFromSupabase();
            }
          },
          icon: const Icon(Icons.login),
          label: const Text('تسجيل الدخول'),
        ),
      ] else
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: gold, side: const BorderSide(color: gold)),
          onPressed: () async {
            await RovixBackend.instance.signOut();
            if (mounted) setState(() {});
          },
          icon: const Icon(Icons.logout),
          label: const Text('تسجيل الخروج'),
        ),
      if (user != null) _tile(Icons.edit_outlined, 'تعديل بيانات الحساب', _editProfile),
      _tile(Icons.receipt_long, 'طلباتي', () => setState(() { tab = 6; _ordersFuture = RovixBackend.instance.getMyOrders(); })),
      _tile(Icons.favorite_border, 'المفضلة', () => setState(() => tab = 2)),
      _tile(Icons.location_on_outlined, 'العناوين', () => _message('سيتم تفعيل العناوين لاحقاً.')),
      _tile(Icons.storefront_outlined, 'لوحة التاجر', () => setState(() => tab = 4)),
      _tile(Icons.settings_outlined, 'الإعدادات', () => _message('الإعدادات قيد التطوير.')),
      _tile(Icons.help_outline, 'المساعدة والدعم', () => _message('سيتم تفعيل الدعم لاحقاً.')),
      const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Text('التسجيل متاح بالبريد الإلكتروني حالياً. الدفع الإلكتروني ورسائل SMS قيد التطوير.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
      ),
    ]);
  }

  Future<void> _editProfile() async {
    final user = RovixBackend.instance.currentUser;
    if (user == null) {
      _message('سجّل الدخول أولاً لتعديل بياناتك.');
      return;
    }
    final metadata = user.userMetadata ?? <String, dynamic>{};
    final nameController = TextEditingController(
      text: (metadata['full_name'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (metadata['phone'] ?? '').toString(),
    );
    var saving = false;
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          backgroundColor: panel,
          title: const Text('تعديل بيانات الحساب', style: TextStyle(color: gold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(labelText: 'الاسم الكامل'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: Colors.redAccent)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
              onPressed: saving ? null : () async {
                if (nameController.text.trim().isEmpty) {
                  refreshDialog(() => error = 'الاسم الكامل مطلوب');
                  return;
                }
                refreshDialog(() { saving = true; error = null; });
                try {
                  await RovixBackend.instance.updateMyProfile(
                    fullName: nameController.text,
                    phone: phoneController.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (e) {
                  refreshDialog(() {
                    saving = false;
                    error = e.toString().replaceFirst('Exception: ', '');
                  });
                }
              },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: black))
                  : const Text('حفظ التغييرات'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    phoneController.dispose();
    if (saved == true && mounted) {
      setState(() {});
      _message('تم تحديث بيانات الحساب.');
    }
  }

  Widget _seller() {
    final user = RovixBackend.instance.currentUser;
    final role = user?.userMetadata?['role']?.toString();
    if (user == null || role != 'seller') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_outlined, color: gold, size: 58),
              const SizedBox(height: 14),
              const Text(
                'لوحة التاجر متاحة لحسابات التجار فقط',
                textAlign: TextAlign.center,
                style: TextStyle(color: cream, fontSize: 17),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
                onPressed: () async {
                  final result = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => const RovixAuthScreen()),
                  );
                  if (result == true && mounted) setState(() {});
                },
                child: const Text('تسجيل الدخول بحساب تاجر'),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.all(18), children: [
    const Text('لوحة التاجر', style: TextStyle(color: gold, fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 14),
    Card(color: panel, child: ListTile(
      leading: const Icon(Icons.add_box_outlined, color: gold),
      title: const Text('إضافة منتج'),
      subtitle: const Text('أضف منتجاً جديداً إلى متجرك'),
      trailing: const Icon(Icons.chevron_left, color: gold),
      onTap: () async {
        final added = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddProductScreen()));
        if (added == true && mounted) {
          await _loadProductsFromSupabase();
          _message('تمت إضافة المنتج بنجاح');
        }
      },
    )),
    Card(
      color: panel,
      child: ListTile(
        leading: const Icon(Icons.inventory_2, color: gold),
        title: const Text('إدارة المنتجات'),
        subtitle: const Text('عرض منتجات متجرك وتعديلها'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SellerProductsScreen()),
          );
          if (mounted) _loadProductsFromSupabase();
        },
      ),
    ),
    Card(
      color: panel,
      child: ListTile(
        leading: const Icon(Icons.shopping_bag, color: gold),
        title: const Text('الطلبات'),
        subtitle: const Text('متابعة المنتجات التي طلبها الزبائن'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SellerOrdersScreen()),
        ),
      ),
    ),
    Card(
      color: panel,
      child: ListTile(
        leading: const Icon(Icons.analytics, color: gold),
        title: const Text('المبيعات والعمولة'),
        subtitle: const Text('ملخص قيمة الطلبات وعمولة المنصة'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SellerStatsScreen()),
        ),
      ),
    ),
    ]);
  }

  Widget _tile(IconData icon, String title, VoidCallback action) => Card(color: panel, child: ListTile(
    leading: Icon(icon, color: gold), title: Text(title),
    trailing: const Icon(Icons.chevron_left, color: gold), onTap: action,
  ));

  void _menu() => showModalBottomSheet(context: context, backgroundColor: panel, builder: (ctx) => Directionality(
    textDirection: TextDirection.rtl,
    child: Wrap(children: [
      ListTile(leading: const Icon(Icons.storefront, color: gold), title: const Text('المتجر'), onTap: () { Navigator.pop(ctx); setState(() => tab = 0); }),
      ListTile(leading: const Icon(Icons.store, color: gold), title: const Text('لوحة التاجر'), onTap: () { Navigator.pop(ctx); setState(() => tab = 4); }),
      ListTile(leading: const Icon(Icons.person, color: gold), title: const Text('حسابي'), onTap: () { Navigator.pop(ctx); setState(() => tab = 3); }),
    ]),
  ));

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}


class ProductDetailScreen extends StatefulWidget {
  final String name, category, image, description;
  final int price, stock;
  final ValueChanged<int> onAdd;
  const ProductDetailScreen({
    super.key,
    required this.name,
    required this.category,
    required this.price,
    required this.image,
    required this.description,
    required this.stock,
    required this.onAdd,
  });
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int quantity = 1;

  @override
  Widget build(BuildContext context) {
    final available = widget.stock > 0;
    final total = widget.price * quantity;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: black,
        appBar: AppBar(
          backgroundColor: black,
          foregroundColor: gold,
          title: const Text('تفاصيل المنتج'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    SizedBox(
                      height: 340,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          widget.image.isEmpty
                              ? const ColoredBox(
                                  color: panel,
                                  child: Icon(Icons.checkroom, color: gold, size: 100),
                                )
                              : Image.network(
                                  widget.image,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const ColoredBox(
                                    color: panel,
                                    child: Icon(Icons.checkroom, color: gold, size: 100),
                                  ),
                                ),
                          Positioned(
                            right: 16,
                            top: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: black.withOpacity(.78),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(widget.category, style: const TextStyle(color: gold)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.name, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 9),
                          Text('${widget.price} د.ع', style: const TextStyle(color: gold, fontSize: 24, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(available ? Icons.check_circle_outline : Icons.remove_circle_outline,
                                  color: available ? Colors.greenAccent : Colors.redAccent, size: 18),
                              const SizedBox(width: 7),
                              Text(
                                available ? 'متوفر في المخزون: ${widget.stock}' : 'نفد من المخزون',
                                style: TextStyle(color: available ? Colors.white70 : Colors.redAccent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          const Text('وصف المنتج', style: TextStyle(color: cream, fontSize: 17, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 7),
                          Text(
                            widget.description.trim().isEmpty ? 'لا يوجد وصف مضاف لهذا المنتج حالياً.' : widget.description,
                            style: const TextStyle(color: Colors.white70, height: 1.6),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              const Text('الكمية', style: TextStyle(color: cream, fontSize: 16)),
                              const Spacer(),
                              IconButton(
                                onPressed: quantity > 1 ? () => setState(() => quantity--) : null,
                                icon: const Icon(Icons.remove_circle_outline, color: gold),
                              ),
                              Text(quantity.toString(), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                              IconButton(
                                onPressed: available && quantity < widget.stock ? () => setState(() => quantity++) : null,
                                icon: const Icon(Icons.add_circle_outline, color: gold),
                              ),
                            ],
                          ),
                          Text('المجموع: $total د.ع', style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: panel,
                  border: Border(top: BorderSide(color: gold.withOpacity(.35))),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
                    onPressed: available ? () { widget.onAdd(quantity); Navigator.pop(context); } : null,
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: Text(
                      available ? 'أضف إلى السلة' : 'غير متوفر حالياً',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerStatsScreen extends StatefulWidget {
  const SellerStatsScreen({super.key});

  @override
  State<SellerStatsScreen> createState() => _SellerStatsScreenState();
}

class _SellerStatsScreenState extends State<SellerStatsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = RovixBackend.instance.getSellerOrders();
  }

  String _money(num value) => '${value.round()} د.ع';

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('المبيعات والعمولة'),
        foregroundColor: gold,
        backgroundColor: black,
        actions: [
          IconButton(
            onPressed: () => setState(() => _future = RovixBackend.instance.getSellerOrders()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: gold));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('تعذر تحميل الملخص. شغّل ملف طلبات التاجر في Supabase أولاً.\n${snapshot.error}', textAlign: TextAlign.center),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          final validRows = rows.where((row) => row['order_status'] != 'cancelled').toList();
          num total = 0;
          num commission = 0;
          final orderIds = <String>{};
          for (final row in validRows) {
            final quantity = (row['quantity'] as num?) ?? 0;
            final unitPrice = (row['unit_price'] as num?) ?? 0;
            final rate = (row['commission_rate'] as num?) ?? 0;
            final lineTotal = quantity * unitPrice;
            total += lineTotal;
            commission += lineTotal * rate / 100;
            orderIds.add((row['order_id'] ?? '').toString());
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _statCard('عدد الطلبات غير الملغاة', orderIds.length.toString(), Icons.receipt_long),
              _statCard('قيمة المنتجات المطلوبة', _money(total), Icons.shopping_bag_outlined),
              _statCard('عمولة ROVIX المسجلة (حسب نسبة كل منتج)', _money(commission), Icons.percent),
              const SizedBox(height: 14),
              const Text(
                'تنبيه: هذه أرقام الطلبات المسجلة غير الملغاة، وليست دليلاً على استلام المبالغ أو إتمام الدفع. لا توجد بوابة دفع إلكتروني مفعّلة حالياً.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _statCard(String title, String value, IconData icon) => Card(
    color: panel,
    child: ListTile(
      leading: Icon(icon, color: gold, size: 30),
      title: Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      subtitle: Text(value, style: const TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.bold)),
    ),
  );
}

class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  late Future<List<Map<String, dynamic>>> _ordersFuture;

  @override
  void initState() {
    super.initState();
    _ordersFuture = RovixBackend.instance.getSellerOrders();
  }

  void _reload() {
    setState(() => _ordersFuture = RovixBackend.instance.getSellerOrders());
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('طلبات منتجات متجرك'),
        foregroundColor: gold,
        backgroundColor: black,
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: gold));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('تعذر تحميل الطلبات. تأكد من تشغيل ملف صلاحية طلبات التاجر في Supabase.', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(snapshot.error.toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _reload, child: const Text('إعادة المحاولة')),
                  ],
                ),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('لا توجد طلبات على منتجات متجرك حالياً'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final order = rows[index];
              final price = (order['unit_price'] as num?)?.round() ?? 0;
              final date = DateTime.tryParse((order['order_created_at'] ?? '').toString());
              final dateText = date == null
                  ? ''
                  : '${date.toLocal().year}/${date.toLocal().month.toString().padLeft(2, '0')}/${date.toLocal().day.toString().padLeft(2, '0')}';
              final rawStatus = (order['order_status'] ?? '').toString();
              final statusLabel = switch (rawStatus) {
                'pending' => 'بانتظار المعالجة',
                'confirmed' => 'تم التأكيد',
                'processing' => 'قيد التجهيز',
                'shipped' => 'تم الشحن',
                'delivered' => 'تم التسليم',
                'cancelled' => 'ملغي',
                _ => rawStatus.isEmpty ? 'غير محدد' : rawStatus,
              };
              return Card(
                color: panel,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((order['product_name'] ?? 'منتج').toString(), style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text('الكمية: ${order['quantity'] ?? 0} • سعر الوحدة: ${price.toString()} د.ع'),
                      Text('حالة الطلب: $statusLabel', style: const TextStyle(color: gold, fontWeight: FontWeight.w600)),
                      if (dateText.isNotEmpty) Text('التاريخ: $dateText', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text('رقم الطلب: ${order['order_id'] ?? ''}', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

class SellerProductsScreen extends StatefulWidget {
  const SellerProductsScreen({super.key});

  @override
  State<SellerProductsScreen> createState() => _SellerProductsScreenState();
}

class _SellerProductsScreenState extends State<SellerProductsScreen> {
  late Future<List<Map<String, dynamic>>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = RovixBackend.instance.getMyProducts();
  }

  void _reload() {
    setState(() => _productsFuture = RovixBackend.instance.getMyProducts());
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المنتجات'),
        foregroundColor: gold,
        backgroundColor: black,
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: gold));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('تعذر تحميل منتجاتك: ${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _reload, child: const Text('إعادة المحاولة')),
                  ],
                ),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('لم تضف منتجات إلى متجرك بعد'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final product = rows[index];
              final price = (product['price'] as num?)?.round() ?? 0;
              return Card(
                color: panel,
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 58,
                      height: 58,
                      child: (product['image_url'] ?? '').toString().isEmpty
                          ? const ColoredBox(
                              color: black,
                              child: Icon(Icons.inventory_2_outlined, color: gold),
                            )
                          : Image.network(
                              product['image_url'].toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const ColoredBox(
                                color: black,
                                child: Icon(Icons.inventory_2_outlined, color: gold),
                              ),
                            ),
                    ),
                  ),
                  title: Text((product['name'] ?? '').toString()),
                  subtitle: Text('${price.toString()} د.ع • المخزون: ${product['stock'] ?? 0}'),
                  trailing: const Icon(Icons.edit_outlined, color: gold),
                  onTap: () async {
                    final changed = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddProductScreen(product: product),
                      ),
                    );
                    if (changed == true && mounted) _reload();
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: gold,
        foregroundColor: black,
        onPressed: () async {
          final added = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const AddProductScreen()),
          );
          if (added == true && mounted) _reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('إضافة منتج'),
      ),
    ),
  );
}

class AddProductScreen extends StatefulWidget {
  final Map<String, dynamic>? product;
  const AddProductScreen({super.key, this.product});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController(text: '1');
  final _imageUrl = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  String? _categoryId;
  bool _loadingCategories = true;
  bool _saving = false;
  XFile? _selectedImage;

  Future<void> _pickImage() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (image != null && mounted) setState(() => _selectedImage = image);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر اختيار الصورة: $e')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      _name.text = (product['name'] ?? '').toString();
      _description.text = (product['description'] ?? '').toString();
      _price.text = (product['price'] ?? '').toString();
      _stock.text = (product['stock'] ?? 0).toString();
      _imageUrl.text = (product['image_url'] ?? '').toString();
      _categoryId = product['category_id']?.toString();
    }
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final rows = await RovixBackend.instance.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        if (_categoryId == null && rows.isNotEmpty) {
          _categoryId = rows.first['id'].toString();
        }
        _loadingCategories = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingCategories = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل الأقسام: $e')));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا توجد أقسام متاحة حالياً')));
      return;
    }
    setState(() => _saving = true);
    try {
      String? imageUrl = _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim();
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) {
          throw StateError('حجم الصورة أكبر من 5 ميغابايت. اختر صورة أصغر.');
        }
        final name = _selectedImage!.name;
        final extension = (name.contains('.') ? name.split('.').last : 'jpg').toLowerCase();
        final contentType = switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => throw StateError('صيغة الصورة غير مدعومة. استخدم JPG أو PNG أو WEBP.'),
        };
        imageUrl = await RovixBackend.instance.uploadProductImage(
          bytes: bytes,
          fileExtension: extension,
          contentType: contentType,
        );
      }
      if (widget.product == null) {
        await RovixBackend.instance.addProduct(
          name: _name.text,
          description: _description.text,
          price: num.parse(_price.text),
          stock: int.parse(_stock.text),
          categoryId: _categoryId!,
          imageUrl: imageUrl,
        );
      } else {
        await RovixBackend.instance.updateProduct(
          productId: widget.product!['id'].toString(),
          name: _name.text,
          description: _description.text,
          price: num.parse(_price.text),
          stock: int.parse(_stock.text),
          categoryId: _categoryId!,
          imageUrl: imageUrl,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('لم تتم إضافة المنتج: $e')));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: gold),
    filled: true,
    fillColor: panel,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: gold.withOpacity(.3)),
    ),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'إضافة منتج' : 'تعديل المنتج'), foregroundColor: gold, backgroundColor: black),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextFormField(controller: _name, decoration: _decoration('اسم المنتج', Icons.shopping_bag_outlined), validator: (v) => v == null || v.trim().isEmpty ? 'اكتب اسم المنتج' : null),
            const SizedBox(height: 13),
            TextFormField(controller: _description, maxLines: 3, decoration: _decoration('وصف المنتج', Icons.description_outlined), validator: (v) => v == null || v.trim().isEmpty ? 'اكتب وصف المنتج' : null),
            const SizedBox(height: 13),
            TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _decoration('السعر بالدينار العراقي', Icons.payments_outlined), validator: (v) { final n = num.tryParse(v ?? ''); return n == null || n <= 0 ? 'أدخل سعراً صحيحاً' : null; }),
            const SizedBox(height: 13),
            TextFormField(controller: _stock, keyboardType: TextInputType.number, decoration: _decoration('الكمية المتوفرة', Icons.inventory_2_outlined), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 0 ? 'أدخل كمية صحيحة' : null; }),
            const SizedBox(height: 13),
            if (_loadingCategories)
              const Center(child: CircularProgressIndicator(color: gold))
            else if (_categories.isEmpty)
              const Text('لم يتم العثور على أقسام. تحقق من اتصال قاعدة البيانات.'),
            if (!_loadingCategories && _categories.isNotEmpty)
              DropdownButtonFormField<String>(
                value: _categoryId,
                decoration: _decoration('القسم', Icons.category_outlined),
                dropdownColor: panel,
                items: _categories.map((row) => DropdownMenuItem<String>(
                  value: row['id'].toString(),
                  child: Text((row['name'] ?? 'قسم').toString()),
                )).toList(),
                onChanged: (value) => setState(() => _categoryId = value),
                validator: (v) => v == null ? 'اختر القسم' : null,
              ),
            const SizedBox(height: 13),
            TextFormField(
              controller: _imageUrl,
              keyboardType: TextInputType.url,
              decoration: _decoration('رابط صورة المنتج (اختياري)', Icons.image_outlined),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickImage,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(_selectedImage == null ? 'اختيار صورة من الهاتف' : 'تغيير الصورة المختارة'),
              style: OutlinedButton.styleFrom(
                foregroundColor: gold,
                side: const BorderSide(color: gold),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
            if (_selectedImage != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(_selectedImage!.path),
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: black),
                onPressed: _saving || _loadingCategories || _categories.isEmpty ? null : _save,
                child: _saving
                    ? const CircularProgressIndicator(color: black)
                    : Text(widget.product == null ? 'حفظ المنتج' : 'حفظ التعديلات', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
