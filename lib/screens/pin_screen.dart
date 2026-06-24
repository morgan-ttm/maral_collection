import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../db/database_helper.dart';

class PinScreen extends StatefulWidget {
  final bool isSetup;
  final VoidCallback onSuccess;
  const PinScreen({super.key, required this.isSetup, required this.onSuccess});
  @override State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  String _pin = '';
  String _confirmPin = '';
  bool _confirming = false;
  String _error = '';

  void _onKey(String key) {
    setState(() {
      _error = '';
      if (key == 'del') {
        if (_confirming) {
          if (_confirmPin.isNotEmpty) _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        } else {
          if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
        }
        return;
      }
      if (_confirming) {
        if (_confirmPin.length < 4) _confirmPin += key;
        if (_confirmPin.length == 4) _checkConfirm();
      } else {
        if (_pin.length < 4) _pin += key;
        if (_pin.length == 4) _checkPin();
      }
    });
  }

  Future<void> _checkPin() async {
    if (widget.isSetup) {
      setState(() => _confirming = true);
    } else {
      final saved = await DatabaseHelper.instance.getSetting('app_pin') ?? '';
      if (_pin == saved) {
        widget.onSuccess();
      } else {
        setState(() { _pin = ''; _error = 'Неверный PIN'; });
        HapticFeedback.heavyImpact();
      }
    }
  }

  Future<void> _checkConfirm() async {
    if (_pin == _confirmPin) {
      await DatabaseHelper.instance.setSetting('app_pin', _pin);
      widget.onSuccess();
    } else {
      setState(() { _confirmPin = ''; _confirming = false; _pin = ''; _error = 'PIN не совпадает'; });
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentPin = _confirming ? _confirmPin : _pin;
    return Scaffold(
      backgroundColor: MC.bg,
      body: SafeArea(child: Column(children: [
        const SizedBox(height: 60),
        const Text('🌿', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        const Text('Maral Collection', style: TextStyle(fontSize: 20, color: MC.goldLight, fontWeight: FontWeight.w500)),
        const SizedBox(height: 40),
        Text(
          widget.isSetup
            ? (_confirming ? 'Повторите PIN' : 'Создайте PIN-код')
            : 'Введите PIN-код',
          style: const TextStyle(fontSize: 16, color: MC.muted),
        ),
        const SizedBox(height: 24),
        // PIN dots
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(4, (i) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          width: 16, height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < currentPin.length ? MC.gold : MC.surface2,
            border: Border.all(color: i < currentPin.length ? MC.gold : MC.border, width: 2),
          ),
        ))),
        const SizedBox(height: 12),
        if (_error.isNotEmpty)
          Text(_error, style: const TextStyle(color: MC.red, fontSize: 13)),
        const Spacer(),
        // Keypad
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
          child: Column(children: [
            for (final row in [['1','2','3'],['4','5','6'],['7','8','9'],['','0','del']])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: row.map((k) {
                  if (k.isEmpty) return const SizedBox(width: 70, height: 70);
                  return GestureDetector(
                    onTap: () { HapticFeedback.lightImpact(); _onKey(k); },
                    child: Container(
                      width: 70, height: 70,
                      decoration: BoxDecoration(
                        color: MC.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: MC.border),
                      ),
                      child: Center(child: k == 'del'
                        ? const Icon(Icons.backspace_outlined, color: MC.muted, size: 22)
                        : Text(k, style: const TextStyle(fontSize: 22, color: MC.text, fontWeight: FontWeight.w400))),
                    ),
                  );
                }).toList()),
              ),
          ]),
        ),
      ])),
    );
  }
}
