import 'dart:convert';
import 'package:flutter/services.dart';

class UserService {
  static bool _isLoggedIn = false; // status login
  static String? _currentUser;     // id user yang sedang login

  Future<List<Map<String, dynamic>>> loadUsers() async {
    final String response = await rootBundle.loadString('assets/users.json');
    final data = json.decode(response) as List<dynamic>;
    return data.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<bool> login(String id, String password) async {
    final users = await loadUsers();
    for (var user in users) {
      if (user['id'] == id && user['password'] == password) {
        _isLoggedIn = true;
        _currentUser = id;
        return true;
      }
    }
    return false;
  }

  static void logout() {
    _isLoggedIn = false;
    _currentUser = null;
  }

  static bool get isLoggedIn => _isLoggedIn;
  static String? get currentUser => _currentUser;
}
