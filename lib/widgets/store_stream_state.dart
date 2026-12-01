import 'package:material_ui/material_ui.dart';

class StoreStreamState extends StatelessWidget {
  const StoreStreamState({
    super.key,
    required this.ready,
    required this.error,
    required this.onRetry,
    required this.child,
    this.errorLabel = 'Could not load data.',
  });

  final bool ready;
  final String? error;
  final Future<void> Function() onRetry;
  final Widget child;
  final String errorLabel;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$errorLabel $error', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => onRetry(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (!ready) {
      return const Center(child: CircularProgressIndicator());
    }
    return child;
  }
}
