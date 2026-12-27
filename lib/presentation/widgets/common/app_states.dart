import 'dart:io' show SocketException, HandshakeException;

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../core/errors/result.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_palette.dart';

/// Vista de error con mensaje accionable y reintento.
///
/// Traduce el fallo técnico a lenguaje comprensible y conserva el detalle
/// técnico en un texto secundario, en lugar de volcar el error crudo.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.title,
    this.retryLabel = 'Try again',
    this.compact = false,
  });

  final Object? error;
  final VoidCallback? onRetry;

  /// Sobrescribe el título derivado del error.
  final String? title;
  final String retryLabel;

  /// Versión reducida, para errores dentro de una tarjeta.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = describeError(error);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(UiConstants.spaceXl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 48 : 64,
                height: compact ? 48 : 64,
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  message.icon,
                  color: scheme.onErrorContainer,
                  size: compact ? 24 : 30,
                ),
              ),
              SizedBox(
                height: compact ? UiConstants.spaceMd : UiConstants.spaceLg,
              ),
              Text(
                title ?? message.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: UiConstants.spaceXs),
              Text(
                message.detail,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: UiConstants.spaceLg),
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(retryLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Vista de estado vacío: explica qué falta y ofrece la acción que lo resuelve.
class AppEmptyView extends StatelessWidget {
  const AppEmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(UiConstants.spaceXl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(icon, size: 30, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: UiConstants.spaceLg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
              if (message != null) ...[
                const SizedBox(height: UiConstants.spaceXs),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (onAction != null && actionLabel != null) ...[
                const SizedBox(height: UiConstants.spaceXl),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
              if (secondaryAction != null) ...[
                const SizedBox(height: UiConstants.spaceSm),
                secondaryAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Mensaje presentable de un error, con icono asociado.
class ErrorDescription {
  const ErrorDescription(this.icon, this.title, this.detail);

  final IconData icon;
  final String title;
  final String detail;
}

/// Convierte cualquier error de la app (o de red) en un mensaje entendible.
///
/// La lógica vive aquí y no en las pantallas: los repositorios ya envuelven los
/// fallos en `AppFailure`, y este helper sólo decide cómo mostrarlos.
ErrorDescription describeError(Object? error) {
  if (error == null) {
    return const ErrorDescription(
      Icons.error_outline_rounded,
      'Something went wrong',
      'An unexpected error occurred.',
    );
  }

  final raw = switch (error) {
    AppFailure failure => failure.message,
    Failure failure => failure.error.message,
    _ => error.toString(),
  };

  final lower = raw.toLowerCase();

  if (error is SocketException || error is HandshakeException) {
    return const ErrorDescription(
      Icons.wifi_off_rounded,
      'No connection',
      'Check your internet connection and try again.',
    );
  }
  if (error is DioException ||
      lower.contains('connection') ||
      lower.contains('socket')) {
    return const ErrorDescription(
      Icons.wifi_off_rounded,
      'No connection',
      'AO3 could not be reached. Check your internet connection.',
    );
  }
  if (lower.contains('cloudflare') || lower.contains('cf_clearance')) {
    return const ErrorDescription(
      Icons.shield_outlined,
      'Blocked by Cloudflare',
      'Open the challenge screen and verify you are human to continue.',
    );
  }
  if (error is DioException &&
      (error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.connectionTimeout)) {
    return const ErrorDescription(
      Icons.schedule_rounded,
      'The request timed out',
      'AO3 is slow to respond. Try again in a moment.',
    );
  }
  if (lower.contains('parse') || lower.contains('format')) {
    return const ErrorDescription(
      Icons.data_object_rounded,
      'Could not read the response',
      'AO3 returned something unexpected. Try again.',
    );
  }
  if (error is AppFailure || error is Failure) {
    return ErrorDescription(
      Icons.error_outline_rounded,
      'Something went wrong',
      raw,
    );
  }
  return ErrorDescription(
    Icons.error_outline_rounded,
    'Something went wrong',
    raw,
  );
}

/// Rating de AO3 como etiqueta de color, centralizado en la paleta del tema.
///
/// Reemplaza al antiguo `TextUtils.ratingColor`, que duplicaba los tonos de
/// `AppColors` y devolvía `null` para ratings desconocidos.
class RatingColor {
  RatingColor._();

  static Color of(BuildContext context, String? rating) =>
      context.palette.ratingColor(rating);

  static Color? nullableOf(BuildContext context, String? rating) =>
      parseWorkRating(rating) == null
      ? null
      : context.palette.ratingColor(rating);
}
