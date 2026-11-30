import 'package:flutter/material.dart';

void main() => runApp(const RovixApp());

const ink = Color(0xFF111111);
const gold = Color(0xFFD6B46A);
const paper = Color(0xFFF4F2ED);

class RovixApp extends StatelessWidget {
  const RovixApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ROVIX',
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: gold),
      appBarTheme: const AppBarTheme(backgroundColor: ink, foregroundColor: gold, centerTitle: true),
    ),
    home: const StoreHome(),
  );
}

class Product {
  const Product(this.name, this.category, this.price, this.symbol);
  final String name;
  final String category;
  final int price;
  final String symbol;
}

const products = <Product>[
  Product('بدلة رياضية رجالية', 'ملابس رياضية', 25000, '👕'),
  Product('قميص رجالي كلاسيكي', 'قمصان', 18000, '👔'),
  Product('حذاء رياضي', 'أحذية', 32000, '👟'),
  Product('جاكيت شتوي', 'ملابس شتوية', 40000, '🧥'),
  Product('ساعة رجالية', 'إكسسوارات', 22000, '⌚'),
  Product('بنطال جينز', 'بناطيل', 20000, '👖'),
];

class StoreHome extends StatefulWidget {
  const StoreHome({super.key});
  @override
  State<StoreHome> createState() => _StoreHomeState();
}

class _StoreHomeState extends State<StoreHome> {
  int tab = 0;
  String category = 'الكل';
  final Set<int> cart = {};
  final Set<int> favourites = {};

  String price(int value) => value.toString() + ' د.ع';

  @override
  Widget build(BuildContext context) {
    final shown = products.asMap().entries.where((entry) {
      final categoryMatch = category == 'الكل' || entry.value.category == category;
      final favouriteMatch = tab != 2 || favourites.contains(entry.key);
      return categoryMatch && favouriteMatch;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ROVIX', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)),
        actions: [
          IconButton(
            onPressed: showCart,
            icon: Badge(
              label: Text(cart.length.toString()),
              isLabelVisible: cart.isNotEmpty,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(children: [
          const DrawerHeader(
            decoration: BoxDecoration(color: ink),
            child: Center(child: Text('ROVIX', style: TextStyle(color: gold, fontSize: 30, fontWeight: FontWeight.bold, letterSpacing: 4))),
          ),
          ListTile(leading: const Icon(Icons.storefront), title: const Text('المتجر'), onTap: () => Navigator.pop(context)),
          ListTile(leading: const Icon(Icons.store), title: const Text('بوابة التاجر التجريبية'), onTap: () {
            Navigator.pop(context);
            message('سيتم تفعيل حسابات التجار بعد ربط قاعدة البيانات والتحقق من الحسابات.');
          }),
          const ListTile(leading: Icon(Icons.info_outline), title: Text('عن ROVIX'), subtitle: Text('منصة تجمع الزبائن وتجار الملابس.')),
        ]),
      ),
      body: tab == 3 ? accountPage() : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [ink, Color(0xFF393126)], begin: Alignment.topRight, end: Alignment.bottomLeft),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تسوّق بثقة', style: TextStyle(color: gold, fontSize: 25, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('اكتشف منتجات التجار في مكان واحد', style: TextStyle(color: Colors.white)),
              SizedBox(height: 14),
              Text('ROVIX  •  STYLE & MORE', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 11)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                hintText: 'ابحث عن منتج...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onChanged: (_) {},
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: ['الكل', 'ملابس رياضية', 'قمصان', 'أحذية', 'ملابس شتوية', 'إكسسوارات', 'بناطيل'].map((item) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(item),
                  selected: category == item,
                  onSelected: (_) => setState(() => category = item),
                  selectedColor: gold.withOpacity(.35),
                ),
              )).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(children: [
              Text(tab == 2 ? 'المفضلة' : 'منتجات مختارة', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              const Text('أسعار تجريبية', style: TextStyle(color: Colors.black54, fontSize: 11)),
            ]),
          ),
          Expanded(
            child: shown.isEmpty
              ? const Center(child: Text('لا توجد منتجات في هذا القسم حالياً'))
              : GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: shown.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .72),
                itemBuilder: (context, index) {
                  final id = shown[index].key;
                  final product = shown[index].value;
                  return Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.black12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: Stack(children: [
                        Container(
                          decoration: const BoxDecoration(color: Color(0xFFE9E5DC), borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
                          child: Center(child: Text(product.symbol, style: const TextStyle(fontSize: 62))),
                        ),
                        Positioned(top: 4, left: 4, child: IconButton(
                          onPressed: () => setState(() => favourites.contains(id) ? favourites.remove(id) : favourites.add(id)),
                          icon: Icon(favourites.contains(id) ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent),
                        )),
                      ])),
                      Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 2), child: Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl, style: const TextStyle(fontWeight: FontWeight.bold))),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(price(product.price), textDirection: TextDirection.rtl, style: const TextStyle(color: Color(0xFF9B772F), fontWeight: FontWeight.bold))),
                      Padding(padding: const EdgeInsets.all(8), child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: gold, minimumSize: const Size(0, 36)),
                        onPressed: () => setState(() => cart.add(id)),
                        child: Text(cart.contains(id) ? 'أُضيفت للسلة' : 'أضف إلى السلة'),
                      )),
                    ]),
                  );
                },
              ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() { tab = value; category = 'الكل'; }),
        indicatorColor: gold.withOpacity(.25),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'الأقسام'),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'المفضلة'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'حسابي'),
        ],
      ),
    );
  }

  Widget accountPage() => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const CircleAvatar(radius: 38, backgroundColor: ink, child: Icon(Icons.person, color: gold, size: 38)),
      const SizedBox(height: 14),
      const Text('مرحباً بك في ROVIX', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('تسجيل الدخول وإنشاء الحساب سيتم تفعيله في المرحلة التالية.', textAlign: TextAlign.center),
      const SizedBox(height: 16),
      FilledButton(onPressed: () => message('سيتم تفعيل الحسابات بعد إعداد خدمة تسجيل الدخول.'), child: const Text('تسجيل الدخول')),
    ]),
  ));

  void showCart() {
    final items = cart.map((id) => products[id]).toList();
    final total = items.fold<int>(0, (sum, item) => sum + item.price);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('سلة التسوق', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (items.isEmpty) const Text('السلة فارغة حالياً'),
          ...items.map((item) => ListTile(title: Text(item.name), trailing: Text(price(item.price)))),
          const Divider(),
          Text('المجموع: ' + price(total), textDirection: TextDirection.rtl, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: items.isEmpty ? null : () {
              Navigator.pop(sheetContext);
              message('هذه نسخة تجريبية. لم يتم تفعيل الطلبات أو الدفع بعد.');
            },
            child: const Text('متابعة الطلب (تجريبي)'),
          ),
        ]),
      ),
    );
  }

  void message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
