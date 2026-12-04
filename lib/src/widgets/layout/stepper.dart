import 'package:flutter/widgets.dart';

import '../../theme/cupertino_ui_alt_theme.dart';
import '../buttons/elevated_button.dart';
import '../buttons/text_button.dart';

enum StepperType { vertical, horizontal }

@immutable
class Step {
  const Step({required this.title, required this.content, this.isActive = true});

  final Widget title;
  final Widget content;
  final bool isActive;
}

/// Minimal mirror of Material's `Stepper`: vertical layout only (`type`
/// is accepted but horizontal layout isn't implemented), composited from
/// native-sourced theme tokens.
class Stepper extends StatelessWidget {
  const Stepper({
    super.key,
    required this.steps,
    this.currentStep = 0,
    this.onStepContinue,
    this.onStepCancel,
    this.type = StepperType.vertical,
  });

  final List<Step> steps;
  final int currentStep;
  final VoidCallback? onStepContinue;
  final VoidCallback? onStepCancel;
  final StepperType type;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoUiAltTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i <= currentStep ? theme.colorScheme.primary : const Color(0xFFE5E5EA),
                        shape: BoxShape.circle,
                      ),
                      child: Text('${i + 1}', style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 12)),
                    ),
                    const SizedBox(width: 12),
                    DefaultTextStyle(style: theme.textTheme.bodyMedium, child: steps[i].title),
                  ],
                ),
                if (i == currentStep) ...[
                  Padding(padding: const EdgeInsets.only(left: 36, top: 8), child: steps[i].content),
                  Padding(
                    padding: const EdgeInsets.only(left: 36, top: 8),
                    child: Row(
                      children: [
                        if (onStepContinue != null)
                          ElevatedButton(onPressed: onStepContinue, child: const Text('Continue')),
                        const SizedBox(width: 8),
                        if (onStepCancel != null)
                          TextButton(onPressed: onStepCancel, child: const Text('Cancel')),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
