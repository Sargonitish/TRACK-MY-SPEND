import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/screens/app_shell.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:spendtrack/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final databaseService = DatabaseService();
  final store = SpendStore(db: databaseService)..initialize();
  runApp(SpendTrackApp(store: store));
}

class SpendTrackApp extends StatelessWidget {
  const SpendTrackApp({super.key, required this.store});

  final SpendStore store;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SpendStore>.value(
      value: store,
      child: Consumer<SpendStore>(
        builder: (context, store, _) {
          return MaterialApp(
            title: 'SpendTrack',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: store.themeMode,
            home: const AppShell(),
          );
        },
      ),
    );
  }
}
