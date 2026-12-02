import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Data access for the ROVIX marketplace.
class RovixBackend {
  RovixBackend._();

  static final RovixBackend instance = RovixBackend._();

  SupabaseClient get client => Supabase.instance.client;
  User? get currentUser => client.auth.currentUser;

  Future<AuthResponse> register({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String role,
    String? storeName,
  }) async {
    if (role != 'customer' && role != 'seller') {
      throw ArgumentError('نوع الحساب غير صالح');
    }
    if (role == 'seller' && (storeName == null || storeName.trim().isEmpty)) {
      throw ArgumentError('اسم المتجر مطلوب لحساب التاجر');
    }

    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'role': role,
        if (storeName != null) 'store_name': storeName.trim(),
      },
    );

    if (response.session != null && response.user != null) {
      await _saveProfile(response.user!, role, fullName, phone, storeName);
    }
    return response;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    if (response.user != null) {
      final metadata = response.user!.userMetadata ?? {};
      await _saveProfile(
        response.user!,
        (metadata['role'] == 'seller') ? 'seller' : 'customer',
        (metadata['full_name'] ?? '').toString(),
        (metadata['phone'] ?? '').toString(),
        metadata['store_name']?.toString(),
      );
    }
    return response;
  }

  Future<void> _saveProfile(
    User user,
    String role,
    String fullName,
    String phone,
    String? storeName,
  ) async {
    await client.from('profiles').upsert({
      'id': user.id,
      'full_name': fullName,
      'phone': phone.isEmpty ? null : phone,
      'role': role,
    });

    if (role == 'seller' && storeName != null && storeName.isNotEmpty) {
      await client.from('seller_profiles').upsert({
        'id': user.id,
        'store_name': storeName,
      });
    }
  }

  Future<void> updateMyProfile({
    required String fullName,
    required String phone,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    final cleanName = fullName.trim();
    final cleanPhone = phone.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('الاسم الكامل مطلوب');
    }

    // Keep editable profile fields in Auth metadata and the public profile row.
    // The role is deliberately excluded so this screen cannot change account permissions.
    await client.auth.updateUser(
      UserAttributes(data: {
        'full_name': cleanName,
        'phone': cleanPhone,
      }),
    );
    await client.from('profiles').update({
      'full_name': cleanName,
      'phone': cleanPhone.isEmpty ? null : cleanPhone,
    }).eq('id', user.id);
  }

  Future<void> signOut() => client.auth.signOut();

  Future<void> sendPasswordReset(String email) async {
    final value = email.trim();
    if (value.isEmpty || !value.contains('@')) {
      throw ArgumentError('أدخل بريدك الإلكتروني الصحيح أولاً');
    }
    await client.auth.resetPasswordForEmail(value);
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final rows = await client
        .from('products')
        .select('id, seller_id, category_id, name, description, price, stock, image_url, categories(name)')
        .eq('is_active', true)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    final rows = await client
        .from('categories')
        .select('id, name')
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<String> createOrder(List<Map<String, dynamic>> items) async {
    if (currentUser == null) {
      throw StateError('يجب تسجيل الدخول لإتمام الطلب');
    }
    if (items.isEmpty) {
      throw ArgumentError('السلة فارغة');
    }
    final result = await client.rpc(
      'create_rovix_order',
      params: {'p_items': items},
    );
    return result.toString();
  }

  Future<String> createQiCardPayment(String orderId) async {
    if (currentUser == null) {
      throw StateError('يجب تسجيل الدخول للدفع');
    }
    final response = await client.functions.invoke(
      'rovix-create-qicard-payment',
      body: {'order_id': orderId},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      final message = data is Map
          ? (data['error'] ?? data['message'] ?? 'تعذر إنشاء رابط الدفع').toString()
          : 'تعذر إنشاء رابط الدفع';
      throw StateError(message);
    }
    final data = response.data;
    if (data is! Map || data['payment_url'] is! String) {
      throw StateError('لم يصل رابط الدفع من QiCard');
    }
    final url = (data['payment_url'] as String).trim();
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw StateError('رابط الدفع غير صالح');
    }
    return url;
  }

  Future<List<Map<String, dynamic>>> getMyOrders() async {
    if (currentUser == null) {
      throw StateError('يجب تسجيل الدخول لعرض الطلبات');
    }
    final rows = await client
        .from('orders')
        .select('id, total_amount, commission_amount, status, created_at')
        .eq('customer_id', currentUser!.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> cancelOrder(String orderId) async {
    if (currentUser == null) {
      throw StateError('يجب تسجيل الدخول لإلغاء الطلب');
    }
    await client.rpc(
      'cancel_rovix_order',
      params: {'p_order_id': orderId},
    );
  }

  Future<List<Map<String, dynamic>>> getSellerOrders() async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    final rows = await client.rpc('get_rovix_seller_orders');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> getMyProducts() async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    final rows = await client
        .from('products')
        .select('id, category_id, name, description, price, stock, image_url, categories(name)')
        .eq('seller_id', user.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> updateProduct({
    required String productId,
    required String name,
    required String description,
    required num price,
    required int stock,
    required String categoryId,
    String? imageUrl,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    await client.from('products').update({
      'category_id': categoryId,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'stock': stock,
      'image_url': imageUrl,
    }).eq('id', productId).eq('seller_id', user.id);
  }

  Future<String> uploadProductImage({
    required Uint8List bytes,
    required String fileExtension,
    required String contentType,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    final safeExtension = fileExtension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.${safeExtension.isEmpty ? 'jpg' : safeExtension}';
    await client.storage.from('rovix-products').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return client.storage.from('rovix-products').getPublicUrl(path);
  }

  Future<void> addProduct({
    required String name,
    required String description,
    required num price,
    required int stock,
    required String categoryId,
    String? imageUrl,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }
    await client.from('products').insert({
      'seller_id': user.id,
      'category_id': categoryId,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'stock': stock,
      'image_url': imageUrl,
    });
  }
}
