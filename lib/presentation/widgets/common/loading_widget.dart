import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';

/// Indicador de carga a pantalla completa.
///
/// Se reserva para operaciones sin forma conocida (arranque del lector, sesión
/// en curso). Cuando se espera contenido con estructura conocida, se usan los
/// esqueletos de `skeletons.dart`.
class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          if (message != null) ...[
            const SizedBox(height: UiConstants.spaceLg),
            Text(
              message!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
