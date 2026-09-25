import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../backend/onsupport_repository.dart';
import '../theme/app_theme_controller.dart';

enum AppSessionPhase {
  loading,
  signedOut,
  pendingApproval,
  profileRequired,
  ready,
  accessDenied,
  failure,
}

/// Centralizes the authenticated profile and derives which part of the app may
/// be mounted. Backend policies remain the authority; this controller prevents
/// inaccessible screens from being reachable through the Flutter navigator.
class AppSessionController extends ChangeNotifier {
  AppSessionController({
    required SupabaseClient client,
    required this.themeController,
    OnSupportRepository? repository,
  }) : _client = client,
       _repository = repository ?? OnSupportRepository(client);

  final SupabaseClient _client;
  final OnSupportRepository _repository;
  final AppThemeController themeController;

  StreamSubscription<AuthState>? _authSubscription;
  AppSessionPhase _phase = AppSessionPhase.loading;
  Map<String, dynamic>? _profile;
  String? _errorMessage;
  bool _initialized = false;
  bool _refreshing = false;
  bool _disposed = false;
  int _requestGeneration = 0;

  AppSessionPhase get phase => _phase;
  Map<String, dynamic>? get profile => _profile;
  String? get errorMessage => _errorMessage;
  bool get isRefreshing => _refreshing;

  String get role => _profile?['papel'] as String? ?? 'requerente';
  String get userName =>
      _profile?['nome_completo'] as String? ??
      _client.auth.currentUser?.email ??
      'Usuário';
  bool get isAdmin => role == 'super_admin';
  bool get canAccessQueue => role == 'super_admin' || role == 'tecnico';

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    _authSubscription = _client.auth.onAuthStateChange.listen(
      _handleAuthStateChange,
    );

    if (_client.auth.currentSession == null) {
      _setSignedOut();
      return;
    }
    await refreshProfile(showLoader: true);
  }

  void _handleAuthStateChange(AuthState state) {
    if (_disposed || state.event == AuthChangeEvent.initialSession) return;

    if (state.event == AuthChangeEvent.signedOut || state.session == null) {
      _setSignedOut();
      return;
    }

    final loadedUserId = _profile?['id'] as String?;
    if (loadedUserId != null && loadedUserId != state.session!.user.id) {
      _requestGeneration++;
      _profile = null;
      _phase = AppSessionPhase.loading;
      _errorMessage = null;
      _notifySafely();
    }

    unawaited(refreshProfile(showLoader: _profile == null));
  }

  Future<void> refreshProfile({bool showLoader = false}) async {
    if (_disposed) return;
    if (_client.auth.currentUser == null) {
      _setSignedOut();
      return;
    }

    final generation = ++_requestGeneration;
    _refreshing = true;
    _errorMessage = null;
    if (showLoader || _profile == null) {
      _phase = AppSessionPhase.loading;
    }
    _notifySafely();

    try {
      final loadedProfile = await _loadProfileWithTriggerRetry();
      if (_disposed || generation != _requestGeneration) return;
      acceptProfile(loadedProfile, invalidatePendingRequests: false);
    } on AuthException catch (error) {
      if (_disposed || generation != _requestGeneration) return;
      _setFailure(error.message);
    } on PostgrestException catch (error) {
      if (_disposed || generation != _requestGeneration) return;
      _setFailure(error.message);
    } catch (_) {
      if (_disposed || generation != _requestGeneration) return;
      _setFailure('Não foi possível carregar seu perfil. Tente novamente.');
    } finally {
      if (!_disposed && generation == _requestGeneration) {
        _refreshing = false;
        _notifySafely();
      }
    }
  }

  Future<Map<String, dynamic>> _loadProfileWithTriggerRetry() async {
    const retryDelays = <Duration>[
      Duration(milliseconds: 150),
      Duration(milliseconds: 350),
    ];

    for (var attempt = 0; ; attempt++) {
      try {
        return await _repository.currentProfile();
      } on PostgrestException catch (error) {
        final profileMayNotExistYet = error.code == 'PGRST116';
        if (!profileMayNotExistYet || attempt >= retryDelays.length) rethrow;
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }
  }

  /// Accepts the profile already returned by login/update to avoid an
  /// unnecessary request and immediately re-evaluate the navigation guard.
  void acceptProfile(
    Map<String, dynamic> value, {
    bool invalidatePendingRequests = true,
  }) {
    if (_disposed) return;
    if (invalidatePendingRequests) _requestGeneration++;

    _profile = Map<String, dynamic>.unmodifiable(
      Map<String, dynamic>.from(value),
    );
    _errorMessage = null;
    themeController.setFromDatabase(value['tema_preferido'] as String?);

    final status = value['estado'] as String?;
    if (status == 'pendente') {
      _phase = AppSessionPhase.pendingApproval;
    } else if (status == 'ativo' && !_hasCompletedProfile(value)) {
      _phase = AppSessionPhase.profileRequired;
    } else if (status == 'ativo') {
      _phase = AppSessionPhase.ready;
    } else {
      _phase = AppSessionPhase.accessDenied;
    }
    _notifySafely();
  }

  bool _hasCompletedProfile(Map<String, dynamic> value) {
    final completedAt = value['perfil_completo_em'];
    if (completedAt == null) return false;
    if (completedAt is String) return completedAt.trim().isNotEmpty;
    return true;
  }

  Future<void> signOut() async {
    _requestGeneration++;
    try {
      await _repository.signOut();
    } finally {
      if (!_disposed) _setSignedOut();
    }
  }

  void _setSignedOut() {
    _requestGeneration++;
    _profile = null;
    _errorMessage = null;
    _refreshing = false;
    _phase = AppSessionPhase.signedOut;
    themeController.reset();
    _notifySafely();
  }

  void _setFailure(String message) {
    _errorMessage = message;
    _refreshing = false;
    _phase = AppSessionPhase.failure;
    _notifySafely();
  }

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestGeneration++;
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }
}

class AppSessionScope extends InheritedNotifier<AppSessionController> {
  const AppSessionScope({
    super.key,
    required AppSessionController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppSessionController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppSessionScope>();
    assert(scope != null, 'AppSessionScope não encontrado no contexto.');
    return scope!.notifier!;
  }

  static AppSessionController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppSessionScope>()
        ?.notifier;
  }
}
