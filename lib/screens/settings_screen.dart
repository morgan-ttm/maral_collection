import 'package:flutter/material.dart';
import '../db/database_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _currentMarkup = 1.3; // По умолчанию 30%
  bool _isLoading = true;

  @override
  void淵nitState() {
    super.initState();
    _loadSettings();
  }

  // Загружаем текущую наценку из базы данных при открытии экрана
  Future<void> _loadSettings() async {
    final markup = await DatabaseHelper.instance.getDefaultMarkup();
    setState(() {
      _currentMarkup = markup;
      _isLoading = false;
    });
  }

  // Сохраняем новое значение
  Future<void> _saveSettings() async {
    await DatabaseHelper.instance.saveDefaultMarkup(_currentMarkup);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Настройки наценки успешно сохранены!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Вычисляем чистый процент для отображения пользователю (например, 1.3 -> 30%)
    int percentText = ((_currentMarkup - 1.0) * 100).round();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки Maral Collection'),
        backgroundColor: Colors.indigo,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Торговая наценка по умолчанию',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Эта наценка автоматически применяется к себестоимости вещей при их приемке из Карго.',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.between,
                            children: [
                              const Text('Процент наценки:', style: TextStyle(fontSize: 16)),
                              Text(
                                '$percentText%',
                                style: const TextStyle(
                                    fontSize: 22, 
                                    fontWeight: FontWeight.bold, 
                                    color: Colors.indigo),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Slider(
                            value: _currentMarkup,
                            min: 1.0,  // 0% наценки (продажа по себестоимости)
                            max: 2.0,  // 100% наценки (удвоение цены)
                            divisions: 20, // Шаг ползунка по 5%
                            activeColor: Colors.indigo,
                            inactiveColor: Colors.indigo.withOpacity(0.2),
                            onChanged: (double newValue) {
                              setState(() {
                                _currentMarkup = newValue;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _saveSettings,
                      child: const Text(
                        'Сохранить изменения',
                        style: TextStyle(fontSize: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}