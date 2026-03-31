import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CaptchaWidget extends StatefulWidget {
  final String question;
  final Function(String) onAnswerChanged;
  final String? errorMessage;

  const CaptchaWidget({
    super.key,
    required this.question,
    required this.onAnswerChanged,
    this.errorMessage,
  });

  @override
  State<CaptchaWidget> createState() => _CaptchaWidgetState();
}

class _CaptchaWidgetState extends State<CaptchaWidget> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.primaryOrange.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
        color: AppTheme.primaryOrange.withOpacity(0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.security,
                color: AppTheme.primaryOrange,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Security Verification',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryOrange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Please type the text shown below:',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(
              child: Text(
                widget.question,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryOrange,
                  letterSpacing: 8,
                  shadows: [
                    Shadow(
                      blurRadius: 2,
                      color: Colors.grey[400]!,
                      offset: const Offset(1, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            onChanged: widget.onAnswerChanged,
            decoration: InputDecoration(
              hintText: 'Enter the text you see above',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: AppTheme.primaryOrange),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              errorText: widget.errorMessage,
              errorStyle: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
