import 'package:supabase_flutter/supabase_flutter.dart';

class SupportService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  // Submit a support ticket
  static Future<bool> submitTicket({
    required String email,
    required String issue,
  }) async {
    try {
      final user = _supabase.auth.currentUser;

      await _supabase.from('support_tickets').insert({
        'user_id': user?.id,
        'email': email,
        'issue': issue,
        'status': 'open',
        'created_at': DateTime.now().toIso8601String(),
      });

      return true;
    } catch (e) {
      print('Error submitting support ticket: $e');
      return false;
    }
  }

  // Get user's support tickets
  static Future<List<Map<String, dynamic>>> getUserTickets() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return [];

      final response = await _supabase
          .from('support_tickets')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error fetching support tickets: $e');
      return [];
    }
  }

  // Update ticket status (for admin use)
  static Future<bool> updateTicketStatus(int ticketId, String status) async {
    try {
      await _supabase
          .from('support_tickets')
          .update({'status': status}).eq('id', ticketId);

      return true;
    } catch (e) {
      print('Error updating ticket status: $e');
      return false;
    }
  }
}
