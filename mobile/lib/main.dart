import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/api.dart';
import 'core/config.dart';
import 'core/local_reminders.dart';
import 'core/stores.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = Api(resolveApiBase());
  final auth = AuthStore(api);
  final cart = CartStore();
  await Future.wait([auth.init(), cart.init()]);
  final reminders = LocalReminders(api, auth);
  runApp(MultiProvider(
    providers: [
      Provider<Api>.value(value: api),
      ChangeNotifierProvider<AuthStore>.value(value: auth),
      ChangeNotifierProvider<CartStore>.value(value: cart),
      Provider<LocalReminders>.value(value: reminders),
    ],
    child: const MasjidApp(),
  ));
  await reminders.start();
}
