# Jayco Flutter App with Supabase Authentication

A beautiful Flutter app with authentication using Supabase, featuring modern UI design with gradient backgrounds and smooth animations.

## Features

- ✅ **Beautiful UI Design** - Modern gradient backgrounds and smooth animations
- ✅ **User Registration** - Sign up with email, password, and full name
- ✅ **User Login** - Secure authentication with Supabase
- ✅ **Password Reset** - Forgot password functionality
- ✅ **Form Validation** - Comprehensive input validation
- ✅ **Responsive Design** - Works on different screen sizes
- ✅ **Auto Authentication** - Remembers user login state

## Screenshots

### Login Page
- Beautiful gradient background
- Clean form design with validation
- Forgot password functionality
- Smooth transitions to sign-up page

### Sign-up Page
- Full name, email, and password fields
- Password confirmation
- Terms and conditions checkbox
- Form validation with error messages

### Home Page
- Welcome message with user information
- Feature cards for navigation
- Logout functionality
- Profile display

## Setup Instructions

### 1. Supabase Setup

1. Go to [supabase.com](https://supabase.com) and create a new project
2. In your Supabase dashboard:
   - Go to Settings > API
   - Copy your **Project URL** and **anon public key**

### 2. Configure the App

1. Open `lib/main.dart`
2. Replace the placeholders with your Supabase credentials:

```dart
await Supabase.initialize(
  url: 'YOUR_SUPABASE_URL', // Replace with your Project URL
  anonKey: 'YOUR_SUPABASE_ANON_KEY', // Replace with your anon public key
);
```

### 3. Supabase Authentication Setup

In your Supabase dashboard:

1. Go to **Authentication > Settings**
2. Configure your **Site URL** (for development: `http://localhost:3000`)
3. Add any additional **Redirect URLs** if needed
4. Configure **Email Templates** under Authentication > Templates (optional)

### 4. Run the App

```bash
flutter pub get
flutter run
```

## Dependencies

- `supabase_flutter: ^2.3.4` - Supabase authentication and database
- `google_fonts: ^6.1.0` - Beautiful typography
- `flutter_svg: ^2.0.9` - SVG image support

## Project Structure

```
lib/
├── main.dart                 # App entry point with Supabase initialization
├── services/
│   └── auth_service.dart     # Authentication service wrapper
├── pages/
│   ├── login_page.dart       # Login screen with beautiful UI
│   ├── signup_page.dart      # Registration screen
│   └── home_page.dart        # Main app screen after login
└── widgets/
    └── auth_wrapper.dart     # Authentication state management
```

## Features Overview

### Authentication Service (`auth_service.dart`)
- Sign up with email/password
- Sign in with email/password
- Sign out functionality
- Password reset
- Authentication state monitoring

### Login Page (`login_page.dart`)
- Email and password input fields
- Form validation
- Forgot password dialog
- Beautiful gradient background
- Smooth transitions

### Sign-up Page (`signup_page.dart`)
- Full name, email, password, and confirm password fields
- Terms and conditions checkbox
- Comprehensive validation
- Beautiful UI matching login page

### Home Page (`home_page.dart`)
- User welcome screen
- Display user information
- Feature cards for navigation
- Logout functionality

## Customization

### Colors
The app uses a beautiful purple gradient theme. To customize colors, update the gradient colors in the page files:

```dart
colors: [
  Color(0xFF667eea), // Light blue-purple
  Color(0xFF764ba2), // Deep purple
],
```

### Typography
The app uses Google Fonts (Poppins). To change the font, update the import in `main.dart`:

```dart
textTheme: GoogleFonts.robotoTextTheme(), // Change to your preferred font
```

## Security Notes

1. **Never commit your Supabase credentials** to version control
2. Use environment variables for production apps
3. Configure proper **Row Level Security (RLS)** policies in Supabase
4. Set up proper **email verification** in production

## Troubleshooting

### Common Issues

1. **Supabase connection errors**: Verify your URL and anon key
2. **Email not sending**: Check your Supabase email configuration
3. **Build errors**: Run `flutter clean && flutter pub get`

## Next Steps

- Add profile editing functionality
- Implement social login (Google, Apple)
- Add dark mode support
- Create additional app features
- Set up push notifications

## Support

For questions about this implementation, please refer to:
- [Supabase Documentation](https://supabase.com/docs)
- [Flutter Documentation](https://docs.flutter.dev)