import 'package:flutter/material.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'screens/main_screen.dart';
import 'screens/pin_screen.dart';
import 'db/database_helper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Supabase is pre-configured with hardcoded keys in supabase_service.dart
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const MaralApp());
}

class MaralApp extends StatelessWidget {
  const MaralApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maral Collection',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.dark(
          primary: const Color(0xFFC9956A),
          secondary: const Color(0xFFE8B98A),
          surface: const Color(0xFF0F3D2E),
          background: const Color(0xFF0A2A1F),
          onPrimary: Colors.white,
          onSurface: const Color(0xFFF5DFC0),
        ),
        scaffoldBackgroundColor: const Color(0xFF0A2A1F),
        cardColor: const Color(0xFF0F3D2E),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F3D2E),
          foregroundColor: Color(0xFFE8B98A),
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Color(0xFFE8B98A),
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Color(0xFF0F3D2E),
          selectedItemColor: Color(0xFFE8B98A),
          unselectedItemColor: Color(0xFF8FBAA0),
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
          unselectedLabelStyle: TextStyle(fontSize: 10),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1A4F3A),
          labelStyle: const TextStyle(color: Color(0xFF8FBAA0)),
          hintStyle: const TextStyle(color: Color(0xFF8FBAA0)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0x40C9956A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0x40C9956A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFC9956A)),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFC9956A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(vertical: 13),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFFF5DFC0)),
          bodyMedium: TextStyle(color: Color(0xFFF5DFC0)),
          bodySmall: TextStyle(color: Color(0xFF8FBAA0)),
          titleLarge: TextStyle(color: Color(0xFFE8B98A), fontWeight: FontWeight.w500),
          titleMedium: TextStyle(color: Color(0xFFE8B98A)),
        ),
        useMaterial3: true,
      ),
      home: const AppWrapper(),
    );
  }
}

// App Colors

class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key});
  @override State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> {
  bool _unlocked = false;
  bool _hasPin = false;
  bool _loading = true;
  bool _settingPin = false;

  @override
  void initState() {
    super.initState();
    _checkPin();
  }

  Future<void> _checkPin() async {
    final pin = await DatabaseHelper.instance.getSetting('app_pin') ?? '';
    setState(() {
      _hasPin = pin.isNotEmpty;
      _unlocked = pin.isEmpty; // Auto unlock if no PIN set
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(
      backgroundColor: MC.bg,
      body: Center(child: CircularProgressIndicator(color: MC.gold)),
    );
    if (_settingPin || (!_unlocked && !_hasPin && _settingPin)) {
      return PinScreen(isSetup: true, onSuccess: () {
        setState(() { _settingPin = false; _unlocked = true; _hasPin = true; });
      });
    }
    if (!_unlocked && _hasPin) {
      return PinScreen(isSetup: false, onSuccess: () => setState(() => _unlocked = true));
    }
    return MainScreen(onSetupPin: () {
      setState(() { _settingPin = true; _unlocked = false; });
    });
  }
}

// Universal image widget - local first, downloads and caches if http
class AppImage extends StatefulWidget {
  final String? path;
  final double? width, height;
  final BoxFit fit;
  final Widget? placeholder;

  const AppImage({super.key, this.path, this.width, this.height,
      this.fit = BoxFit.cover, this.placeholder});

  @override
  State<AppImage> createState() => _AppImageState();
}

class _AppImageState extends State<AppImage> {
  // Static cache: url -> local path
  static final Map<String, String> _cache = {};
  String? _localPath;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // Set local path immediately (synchronous) to avoid loading flash
    final p = widget.path;
    if (p != null && p.isNotEmpty && !p.startsWith('http')) {
      _localPath = p;
    } else if (p != null && p.isNotEmpty) {
      // Check memory cache first
      if (_cache.containsKey(p)) {
        _localPath = _cache[p];
      } else {
        _resolve(); // async for http
      }
    }
  }

  @override
  void didUpdateWidget(AppImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _resolve();
  }

  Future<void> _resolve() async {
    final path = widget.path;
    if (path == null || path.isEmpty) return;
    
    if (!path.startsWith('http')) {
      // Local file - set synchronously, no async needed
      _localPath = path;
      if (mounted) setState(() {});
      return;
    }

    // Check memory cache
    if (_cache.containsKey(path)) {
      if (mounted) setState(() => _localPath = _cache[path]);
      return;
    }

    // Check if already cached on disk
    try {
      final dir = await getTemporaryDirectory();
      final fname = path.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._]'), '_');
      final cached = File('${dir.path}/img_cache_$fname');
      if (await cached.exists()) {
        _cache[path] = cached.path;
        if (mounted) setState(() => _localPath = cached.path);
        return;
      }

      // Download and cache
      if (mounted) setState(() => _loading = true);
      final res = await http.get(Uri.parse(path)).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        await cached.writeAsBytes(res.bodyBytes);
        _cache[path] = cached.path;
        if (mounted) setState(() { _localPath = cached.path; _loading = false; });
      } else {
        if (mounted) setState(() => _loading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _loadingWidget();
    if (_localPath == null || _localPath!.isEmpty) return widget.placeholder ?? _empty();
    final file = File(_localPath!);
    return Image.file(file, width: widget.width, height: widget.height, fit: widget.fit,
        errorBuilder: (ctx, e, st) => _empty());
  }

  Widget _empty() => Container(
    width: widget.width, height: widget.height,
    color: const Color(0xFF0F3D2E),
    child: const Icon(Icons.image_outlined, color: Color(0x40C9956A), size: 32),
  );

  Widget _loadingWidget() => Container(
    width: widget.width, height: widget.height,
    color: const Color(0xFF0F3D2E),
    child: const Center(child: SizedBox(width: 20, height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC9956A)))),
  );
}

class MC {
  // v52 — Dark green theme (Maral Collection original)
  static const bg       = Color(0xFF0A2A1F);
  static const surface  = Color(0xFF0F3D2E);
  static const surface2 = Color(0xFF1A4F3A);
  static const surface3 = Color(0xFF1F5A42);

  static const gold      = Color(0xFFC9956A);
  static const goldLight = Color(0xFFE8B98A);
  static const goldPale  = Color(0xFFF5DFC0);
  static const goldGlow  = Color(0x33C9956A);

  // Aliases for new screens that use text/textSub/muted
  static const text      = Color(0xFFF5DFC0);   // = goldPale
  static const textSub   = Color(0xFFE8B98A);   // = goldLight
  static const muted     = Color(0xFF8FBAA0);
  static const border    = Color(0x40C9956A);
  static const borderGold= Color(0x60C9956A);

  static const green  = Color(0xFF8FD45F);
  static const red    = Color(0xFFF09595);
  static const orange = Color(0xFFE8B06A);
  static const blue   = Color(0xFF7EC8C8);

  static const gradStart = Color(0xFF0F3D2E);
  static const gradEnd   = Color(0xFF0A2A1F);
}
