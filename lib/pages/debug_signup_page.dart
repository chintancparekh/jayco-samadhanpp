import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class DebugSignupPage extends StatefulWidget {
  const DebugSignupPage({super.key});

  @override
  State<DebugSignupPage> createState() => _DebugSignupPageState();
}

class _DebugSignupPageState extends State<DebugSignupPage> {
  final _emailController = TextEditingController(text: 'test@example.com');
  final _passwordController = TextEditingController(text: 'password123');
  final _companyController = TextEditingController(text: 'Test Company');
  final _nameController = TextEditingController(text: 'Test Person');
  final _phoneController = TextEditingController(text: '1234567890');
  final _gstController = TextEditingController(text: 'TEST123456');

  bool _isLoading = false;
  String _debugLog = '';

  void _addLog(String message) {
    setState(() {
      _debugLog += '${DateTime.now()}: $message\n';
    });
    print(message);
  }

  Future<void> _testDatabaseConnection() async {
    _addLog('Testing database connection...');
    final isConnected = await AuthService.testDatabaseConnection();
    _addLog('Database connection: ${isConnected ? "SUCCESS" : "FAILED"}');
  }

  Future<void> _testSignup() async {
    setState(() {
      _isLoading = true;
      _debugLog = '';
    });

    _addLog('Starting signup test...');

    try {
      _addLog('Email: ${_emailController.text}');
      _addLog('Company: ${_companyController.text}');
      _addLog('Contact: ${_nameController.text}');

      final response = await AuthService.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
        companyName: _companyController.text,
        contactNumber: _phoneController.text,
        gstNumber: _gstController.text,
      );

      _addLog('Signup response received');
      _addLog('User ID: ${response.user?.id}');
      _addLog('User email: ${response.user?.email}');
      _addLog('User confirmed: ${response.user?.emailConfirmedAt != null}');

      if (response.user != null) {
        _addLog('User metadata: ${response.user!.userMetadata}');

        // Test getting business data
        _addLog('Testing business data retrieval...');
        final businessData = await AuthService.getBusinessData();
        _addLog('Business data: $businessData');
      }
    } catch (error) {
      _addLog('ERROR: $error');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Debug Signup', style: GoogleFonts.inter()),
        backgroundColor: AppTheme.primaryOrange,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Test form
            Expanded(
              flex: 1,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      decoration: const InputDecoration(labelText: 'Password'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _companyController,
                      decoration:
                          const InputDecoration(labelText: 'Company Name'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      decoration:
                          const InputDecoration(labelText: 'Contact Person'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneController,
                      decoration: const InputDecoration(labelText: 'Phone'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _gstController,
                      decoration:
                          const InputDecoration(labelText: 'GST Number'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed:
                                _isLoading ? null : _testDatabaseConnection,
                            child: const Text('Test Database'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _testSignup,
                            child: _isLoading
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : const Text('Test Signup'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Debug log
            Expanded(
              flex: 1,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Debug Log:',
                          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setState(() => _debugLog = ''),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    const Divider(),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          _debugLog.isEmpty ? 'No logs yet...' : _debugLog,
                          style: GoogleFonts.robotoMono(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _companyController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _gstController.dispose();
    super.dispose();
  }
}
