import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_page.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  final store = AppStore();
  await store.load();
  runApp(RemaApp(store: store));
  if (store.shouldAutoRefreshRates) {
    store.refreshLiveRates();
  }
}

class RemaApp extends StatelessWidget {
  const RemaApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rema 订阅日历',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        splashFactory: InkSparkle.splashFactory,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF111114),
          surface: Colors.white,
          surfaceContainerHighest: Color(0xFFF3F3F7),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          },
        ),
      ),
      home: HomePage(store: store),
    );
  }
}
