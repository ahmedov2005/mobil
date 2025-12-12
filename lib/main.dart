import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TTJApp());
}

class TTJApp extends StatelessWidget {
  const TTJApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TTJ Portal',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0056D2)),
        textTheme: GoogleFonts.poppinsTextTheme(),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade50,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
      ),
      home: const LoginScreen(),
    );
  }
}

// ==================== MODELS ====================

class Room {
  final int id;
  final String building;
  final String roomNumber;
  final int price;
  final String status;

  Room({
    required this.id,
    required this.building,
    required this.roomNumber,
    required this.price,
    required this.status,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] ?? 0,
      building: json['building'] ?? 'TTJ Binosi',
      roomNumber: json['number']?.toString() ?? json['room_number']?.toString() ?? '0',
      price: json['price'] ?? 0,
      status: json['status'] ?? 'available',
    );
  }
}

class MyBooking {
  final int id;
  final String roomNumber;
  final String status;
  final String dateRange;
  final int price;

  MyBooking({
    required this.id,
    required this.roomNumber,
    required this.status,
    required this.dateRange,
    required this.price,
  });

  factory MyBooking.fromJson(Map<String, dynamic> json) {
    return MyBooking(
      id: json['id'] ?? 0,
      roomNumber: json['room_number']?.toString() ?? 'Noma\'lum',
      status: json['status'] ?? 'pending',
      dateRange: "${json['checkin']} - ${json['checkout']}",
      price: json['price'] ?? 0,
    );
  }
}

// ==================== API SERVICE ====================

class ApiService {
  static const String baseUrl = "https://ttj.mdomoi.uz";

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  // LOGIN
  static Future<bool> login(String login, String password) async {
    final url = Uri.parse('$baseUrl/api/v1/auth/login/');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': login, 'password': password}),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['token'] != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', data['token']);
        }
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // REGISTRATSIYA
  static Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    required String username,
    required String password,
    required String passport,
    required String pinfl,
    required String phone,
  }) async {
    final url = Uri.parse('$baseUrl/api/v1/auth/register/');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'first_name': firstName,
          'last_name': lastName,
          'username': username,
          'password': password,
          'passport_no': passport,
          'pinfl': pinfl,
          'phone': phone,
        }),
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'message': 'Muvaffaqiyatli ro\'yxatdan o\'tdingiz!'};
      } else {
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['username'] != null) return {'success': false, 'message': 'Bu login band.'};
          if (errorData['pinfl'] != null) return {'success': false, 'message': 'Bu PINFL avval ro\'yxatdan o\'tgan.'};
          return {'success': false, 'message': 'Xatolik: ${response.body}'};
        } catch (_) {
          return {'success': false, 'message': 'Server xatosi (${response.statusCode})'};
        }
      }
    } catch (e) {
      return {'success': false, 'message': 'Internet bilan aloqa yo\'q'};
    }
  }

  // XONALARNI OLISH
  static Future<List<Room>> getRooms() async {
    final url = Uri.parse('$baseUrl/api/v1/rooms/');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList.map((json) => Room.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // BRON QILISH (SANALI)
  static Future<Map<String, dynamic>> bookRoomWithDates({
    required int roomId,
    required DateTime checkin,
    required DateTime checkout,
  }) async {
    final url = Uri.parse('$baseUrl/api/v1/book_room/');
    final token = await getToken();
    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'room_id': roomId,
          'checkin': checkin.toIso8601String(),
          'checkout': checkout.toIso8601String(),
        }),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'message': 'Xona muvaffaqiyatli bron qilindi!'};
      } else {
        final errorData = jsonDecode(response.body);
        return {'success': false, 'message': errorData['error'] ?? 'Xatolik yuz berdi'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Internet bilan aloqa yo\'q'};
    }
  }

  // MENING BRONLARIM
  static Future<List<MyBooking>> getMyBookings() async {
    final url = Uri.parse('$baseUrl/api/v1/my_bookings/');
    final token = await getToken();
    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList.map((json) => MyBooking.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }
}

// ==================== SCREENS ====================

// LOGIN SCREEN
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _loginController = TextEditingController();
  final _passController = TextEditingController();
  bool _isLoading = false;

  void _handleLogin() async {
    if (_loginController.text.isEmpty || _passController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Maydonlarni to'ldiring")));
      return;
    }
    setState(() => _isLoading = true);
    final success = await ApiService.login(_loginController.text, _passController.text);
    setState(() => _isLoading = false);
    if (success && mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RoomListScreen()));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Login yoki parol xato!"), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.apartment_rounded, size: 80, color: Color(0xFF0056D2)),
              const SizedBox(height: 20),
              const Text("TTJ Tizimi", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF0056D2))),
              const SizedBox(height: 40),
              TextField(controller: _loginController, decoration: const InputDecoration(labelText: "Login (Username)", prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 16),
              TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: "Parol", prefixIcon: Icon(Icons.lock))),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity, height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text("KIRISH", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                child: const Text("Ro'yxatdan o'tish", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// REGISTER SCREEN
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passportController = TextEditingController();
  final _pinflController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  void _handleRegister() async {
    if (_firstNameController.text.isEmpty || _lastNameController.text.isEmpty ||
        _passportController.text.isEmpty || _pinflController.text.isEmpty ||
        _phoneController.text.isEmpty || _usernameController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Barcha maydonlarni to'ldiring!")));
      return;
    }
    if (_pinflController.text.length != 14) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("PINFL 14 ta raqam bo'lishi shart!")));
      return;
    }

    setState(() => _isLoading = true);
    final result = await ApiService.register(
      firstName: _firstNameController.text, lastName: _lastNameController.text,
      username: _usernameController.text, password: _passwordController.text,
      passport: _passportController.text.toUpperCase(), pinfl: _pinflController.text, phone: _phoneController.text,
    );
    setState(() => _isLoading = false);

    if (mounted) {
      if (result['success']) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message']), backgroundColor: Colors.green));
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message']), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Ro'yxatdan o'tish")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.person_add_alt_1_rounded, size: 60, color: Color(0xFF0056D2)),
            const SizedBox(height: 20),
            TextField(controller: _firstNameController, decoration: const InputDecoration(labelText: "Ism", prefixIcon: Icon(Icons.person))),
            const SizedBox(height: 12),
            TextField(controller: _lastNameController, decoration: const InputDecoration(labelText: "Familiya", prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 12),
            TextField(controller: _passportController, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: "Passport Seriya (AA1234567)", prefixIcon: Icon(Icons.credit_card))),
            const SizedBox(height: 12),
            TextField(controller: _pinflController, keyboardType: TextInputType.number, maxLength: 14, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: "PINFL (JSHSHIR - 14 raqam)", prefixIcon: Icon(Icons.numbers), counterText: "")),
            const SizedBox(height: 12),
            TextField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "Telefon (+998...)", prefixIcon: Icon(Icons.phone))),
            const SizedBox(height: 12),
            TextField(controller: _usernameController, decoration: const InputDecoration(labelText: "Login (Username)", prefixIcon: Icon(Icons.account_circle))),
            const SizedBox(height: 12),
            TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: "Parol", prefixIcon: Icon(Icons.lock))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 55,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleRegister,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text("RO'YXATDAN O'TISH", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== ROOM LIST SCREEN ====================

class RoomListScreen extends StatefulWidget {
  const RoomListScreen({super.key});
  @override
  State<RoomListScreen> createState() => _RoomListScreenState();
}

class _RoomListScreenState extends State<RoomListScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Xonalar"),
        backgroundColor: const Color(0xFF0056D2),
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.assignment_turned_in), tooltip: "Mening bronlarim", onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyBookingsScreen()))),
          IconButton(icon: const Icon(Icons.logout), onPressed: () async { final prefs = await SharedPreferences.getInstance(); await prefs.clear(); if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen())); })
        ],
      ),
      body: FutureBuilder<List<Room>>(
        future: ApiService.getRooms(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("Hozircha xonalar yo'q"));

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: snapshot.data!.length,
            itemBuilder: (ctx, index) {
              final room = snapshot.data![index];
              final isFull = room.status != 'available';
              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isFull ? Colors.red.shade100 : Colors.green.shade100,
                    child: Icon(Icons.bed, color: isFull ? Colors.red : Colors.green),
                  ),
                  title: Text("Xona №${room.roomNumber}", style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("Narxi: ${room.price} so'm | ${room.building}"),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room))),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ==================== ROOM DETAIL SCREEN WITH DATE PICKER ====================

class RoomDetailScreen extends StatefulWidget {
  final Room room;
  const RoomDetailScreen({super.key, required this.room});
  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  bool _isProcessing = false;
  DateTimeRange? _selectedDateRange;

  void _pickDateRange() async {
    final now = DateTime.now();
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1),
      initialDateRange: _selectedDateRange,
    );
    if (picked != null) setState(() { _selectedDateRange = picked; });
  }

  void _confirmBooking() {
    if (_selectedDateRange == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Iltimos, bron qilish uchun sanani tanlang!")));
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Tasdiqlash"),
        content: Text("Siz rostdan ham ${widget.room.roomNumber}-xonani ${_selectedDateRange!.start.toLocal().toShortDateString()} - ${_selectedDateRange!.end.toLocal().toShortDateString()} sanalarida bron qilmoqchimisiz?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Yo'q")),
          ElevatedButton(onPressed: () { Navigator.pop(ctx); _sendBookingRequest(); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white), child: const Text("Ha, Bron qilish")),
        ],
      ),
    );
  }

  void _sendBookingRequest() async {
    setState(() => _isProcessing = true);
    final result = await ApiService.bookRoomWithDates(roomId: widget.room.id, checkin: _selectedDateRange!.start, checkout: _selectedDateRange!.end);
    setState(() => _isProcessing = false);

    if (mounted) {
      if (result['success']) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 50),
            title: const Text("Muvaffaqiyatli!"),
            content: Text(result['message']),
            actions: [
              TextButton(onPressed: () { Navigator.pop(ctx); Navigator.pop(context); }, child: const Text("OK")),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message']), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Xona ${widget.room.roomNumber}")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(height: 200, width: double.infinity, decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.bed_rounded, size: 100, color: Color(0xFF0056D2))),
            const SizedBox(height: 24),
            _infoRow("Bino:", widget.room.building),
            _infoRow("Xona raqami:", widget.room.roomNumber),
            _infoRow("Narxi (oyiga):", "${widget.room.price} so'm"),
            _infoRow("Holati:", widget.room.status == 'available' ? "Bo'sh" : "Band", color: widget.room.status == 'available' ? Colors.green : Colors.red),
            const SizedBox(height: 20),
            Row(
              children: [
                ElevatedButton(onPressed: _pickDateRange, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white), child: const Text("Sanani tanlash")),
                const SizedBox(width: 12),
                if (_selectedDateRange != null) Text("${_selectedDateRange!.start.toLocal().toShortDateString()} - ${_selectedDateRange!.end.toLocal().toShortDateString()}", style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity, height: 55,
              child: ElevatedButton(
                onPressed: (_isProcessing || widget.room.status != 'available') ? null : _confirmBooking,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), disabledBackgroundColor: Colors.grey.shade300),
                child: _isProcessing ? const CircularProgressIndicator(color: Colors.white) : const Text("XONANI BRON QILISH", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Color? color}) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey)), Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color ?? Colors.black))]));
  }
}

// ==================== MY BOOKINGS SCREEN ====================

class MyBookingsScreen extends StatelessWidget {
  const MyBookingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Mening Bronlarim"), backgroundColor: const Color(0xFF0056D2), foregroundColor: Colors.white),
      body: FutureBuilder<List<MyBooking>>(
        future: ApiService.getMyBookings(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("Sizda hali bronlar yo'q"));

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snapshot.data!.length,
            itemBuilder: (ctx, index) {
              final booking = snapshot.data![index];
              Color statusColor = booking.status == 'cancelled' ? Colors.red : (booking.status == 'active' ? Colors.green : Colors.orange);
              String statusText = booking.status == 'cancelled' ? "Bekor qilingan" : (booking.status == 'active' ? "Tasdiqlangan" : "Kutilmoqda");

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text("Xona №${booking.roomNumber}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: statusColor)), child: Text(statusText, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)))]),
                      const Divider(height: 20),
                      Row(children: [const Icon(Icons.calendar_today, size: 16, color: Colors.grey), const SizedBox(width: 8), Text(booking.dateRange)]),
                      Row(children: [const Icon(Icons.monetization_on, size: 16, color: Colors.grey), const SizedBox(width: 8), Text("${booking.price} so'm")]),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ==================== DATE EXTENSION ====================
extension DateHelpers on DateTime {
  String toShortDateString() => "${day.toString().padLeft(2,'0')}.${month.toString().padLeft(2,'0')}.${year}";
}
