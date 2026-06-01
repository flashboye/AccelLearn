// lib/utils/error_handler.dart

class ErrorHandler {
  /// Takes any raw exception and returns a clean, user-friendly string
  static String clean(dynamic error) {
    final errorStr = error.toString().toLowerCase();

    // 1. Network & Connection Errors
    if (errorStr.contains('socketexception') ||
        errorStr.contains('failed host lookup') ||
        errorStr.contains('network is unreachable') ||
        errorStr.contains('connection refused') ||
        errorStr.contains('connection reset') ||
        errorStr.contains('connection closed') ||
        errorStr.contains('no address associated') ||
        errorStr.contains('errno = 101') ||
        errorStr.contains('errno = 110') ||
        errorStr.contains('errno = 111')) {
      return 'No internet connection. Please check your network and try again.';
    }

    // 2. Timeout Errors
    if (errorStr.contains('timeoutexception') ||
        errorStr.contains('timed out') ||
        errorStr.contains('deadline exceeded')) {
      return 'The connection timed out. Please check your internet and try again.';
    }

    // 3. Supabase Auth Errors
    if (errorStr.contains('invalid login credentials')) {
      return 'Incorrect email or password.';
    }
    if (errorStr.contains('user already registered') ||
        errorStr.contains('already been registered')) {
      return 'An account with this email already exists.';
    }
    if (errorStr.contains('email not confirmed')) {
      return 'Please verify your email first. Check your inbox for the verification link.';
    }
    if (errorStr.contains('invalid email')) {
      return 'Please enter a valid email address.';
    }
    if (errorStr.contains('weak password') ||
        errorStr.contains('password should be')) {
      return 'Password is too weak. Use at least 6 characters with letters and numbers.';
    }
    if (errorStr.contains('refresh_token_not_found') ||
        errorStr.contains('session expired') ||
        errorStr.contains('jwt expired') ||
        errorStr.contains('token is expired')) {
      return 'Your session has expired. Please log in again.';
    }
    if (errorStr.contains('not authorized') ||
        errorStr.contains('permission denied') ||
        errorStr.contains('row-level security')) {
      return 'You don\'t have permission to do that. Please log in again.';
    }
    if (errorStr.contains('too many requests') ||
        errorStr.contains('rate limit')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }

    // 4. Payment Errors
    if (errorStr.contains('payment') && errorStr.contains('fail')) {
      return 'Payment failed. Please try again or use a different payment method.';
    }
    if (errorStr.contains('transaction')) {
      return 'Transaction could not be completed. Please try again.';
    }

    // 5. Storage / File Errors
    if (errorStr.contains('storage') && errorStr.contains('exceeded')) {
      return 'Storage limit exceeded. Please contact support.';
    }
    if (errorStr.contains('file too large') || errorStr.contains('payload too large')) {
      return 'The file is too large. Please choose a smaller file.';
    }
    if (errorStr.contains('unsupported') && errorStr.contains('format')) {
      return 'That file format is not supported. Please use PDF, JPG, or PNG.';
    }

    // 6. Database Errors
    if (errorStr.contains('duplicate key') || errorStr.contains('unique constraint')) {
      return 'This item already exists.';
    }
    if (errorStr.contains('foreign key') || errorStr.contains('not found')) {
      return 'The requested item could not be found.';
    }

    // 7. Server Errors
    if (errorStr.contains('500') || errorStr.contains('internal server error')) {
      return 'Our servers are having a problem. Please try again in a few minutes.';
    }
    if (errorStr.contains('503') || errorStr.contains('service unavailable')) {
      return 'The service is temporarily unavailable. Please try again later.';
    }
    if (errorStr.contains('502') || errorStr.contains('bad gateway')) {
      return 'Server connection issue. Please try again in a moment.';
    }

    // 8. Certificate / SSL Errors
    if (errorStr.contains('certificate') ||
        errorStr.contains('handshake') ||
        errorStr.contains('ssl')) {
      return 'Secure connection failed. Please check your network or try again.';
    }

    // 9. Default Fallback
    return 'Something went wrong. Please try again later.';
  }

  /// Returns true if the error is a network/connectivity issue
  static bool isNetworkError(dynamic error) {
    final s = error.toString().toLowerCase();
    return s.contains('socketexception') ||
        s.contains('failed host lookup') ||
        s.contains('network is unreachable') ||
        s.contains('connection refused') ||
        s.contains('timeoutexception') ||
        s.contains('timed out') ||
        s.contains('no address associated');
  }
}