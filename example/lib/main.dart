import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';
import 'package:flutter/widgets.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoUiAltTheme(
      child: WidgetsApp(
        color: const Color(0xFF007AFF),
        builder: (context, _) => const ButtonGallery(),
      ),
    );
  }
}

class ButtonGallery extends StatelessWidget {
  const ButtonGallery({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 44,
              width: 200,
              child: ElevatedButton(
                onPressed: () => debugPrint('elevated pressed'),
                child: const Text('Elevated'),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              width: 200,
              child: OutlinedButton(
                onPressed: () => debugPrint('outlined pressed'),
                child: const Text('Outlined'),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              width: 200,
              child: TextButton(
                onPressed: () => debugPrint('text pressed'),
                child: const Text('Text'),
              ),
            ),
            const SizedBox(height: 16),
            IconButton(
              icon: const Icon(IconData(0xe5ca)),
              onPressed: () => debugPrint('icon pressed'),
            ),
          ],
        ),
      ),
    );
  }
}
