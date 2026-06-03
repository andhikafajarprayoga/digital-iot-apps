import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ToggleControl extends StatelessWidget {
  final bool value;
  final bool isSending;
  final IconData icon;
  final Color activeColor;
  final ValueChanged<bool> onChanged;
  final String semanticsLabel;

  const ToggleControl({
    Key? key,
    required this.value,
    required this.onChanged,
    required this.icon,
    required this.activeColor,
    this.isSending = false,
    this.semanticsLabel = 'Toggle',
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isSending
          ? null
          : () {
              HapticFeedback.lightImpact();
              onChanged(!value);
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 56,
        height: 32,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: value ? activeColor : const Color(0xFF94A3B8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: value ? activeColor : const Color(0xFF94A3B8),
                ),
              ),
            ),
            if (isSending)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Placeholder widgets for servo and buzzer controls to be implemented later.
class ServoControlPlaceholder extends StatelessWidget {
  final double value;
  final bool isSending;
  final ValueChanged<double> onChanged;
  final VoidCallback onSend;

  const ServoControlPlaceholder({
    Key? key,
    required this.value,
    required this.onChanged,
    required this.onSend,
    this.isSending = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slider(
          value: value,
          min: 0,
          max: 180,
          divisions: 18,
          label: value.round().toString(),
          onChanged: isSending ? null : onChanged,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 40,
          child: ElevatedButton(
            onPressed: isSending ? null : onSend,
            child: isSending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Kirim Servo'),
          ),
        ),
      ],
    );
  }
}

class BuzzerControlPlaceholder extends StatelessWidget {
  final bool value;
  final String duration;
  final bool isSending;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onDurationChanged;
  final VoidCallback onSend;

  const BuzzerControlPlaceholder({
    Key? key,
    required this.value,
    required this.duration,
    required this.onToggle,
    required this.onDurationChanged,
    required this.onSend,
    this.isSending = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Durasi (ms)',
                ),
                keyboardType: TextInputType.number,
                onChanged: onDurationChanged,
              ),
            ),
            const SizedBox(width: 8),
            ToggleControl(
              value: value,
              isSending: isSending,
              icon: Icons.volume_up,
              activeColor: const Color(0xFF3B82F6),
              onChanged: onToggle,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 40,
          child: ElevatedButton(
            onPressed: isSending ? null : onSend,
            child: isSending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Kirim Buzzer'),
          ),
        ),
      ],
    );
  }
}
