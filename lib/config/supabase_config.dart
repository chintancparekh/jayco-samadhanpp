// Configuration file for Supabase credentials
//
// IMPORTANT: Replace these values with your actual Supabase project credentials
// You can find these in your Supabase dashboard under Settings > API
//
// DO NOT commit real credentials to version control in production!
// Use environment variables or secure configuration management instead.

class SupabaseConfig {
  // Replace with your Supabase project URL
  // Example: https://xyzabcdefg.supabase.co
  static const String supabaseUrl = 'https://beidzljmokgokovpnaxx.supabase.co';

  // Replace with your Supabase anon public key
  // Example: eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJlaWR6bGptb2tnb2tvdnBuYXh4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njc2MDg5NjQsImV4cCI6MjA4MzE4NDk2NH0.77U68fnoOGSw8EvuYMUoKJZQaUmgLhntHRKmyJLAPvM';
}

// Instructions:
// 1. Create a new project at https://supabase.com
// 2. Go to Settings > API in your Supabase dashboard
// 3. Copy the Project URL and replace 'YOUR_SUPABASE_URL' above
// 4. Copy the anon public key and replace 'YOUR_SUPABASE_ANON_KEY' above
// 5. Save this file and restart your Flutter app
