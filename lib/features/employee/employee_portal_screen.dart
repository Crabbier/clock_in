import '../../l10n/ui_text.dart';
import 'package:flutter/material.dart';

import '../../data/employee_api.dart';
import '../../l10n/language_picker.dart';

class EmployeePortalScreen extends StatefulWidget {
  const EmployeePortalScreen({
    required this.api,
    required this.onLocaleChanged,
    super.key,
  });

  final EmployeeApi api;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<EmployeePortalScreen> createState() => _EmployeePortalScreenState();
}

class _EmployeePortalScreenState extends State<EmployeePortalScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _shifts = [];
  List<Map<String, dynamic>> _leaveRequests = [];
  List<Map<String, dynamic>> _calendarEvents = [];
  int _selectedPage = 0;
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedCalendarDate = DateTime.now();
  bool _isBusy = false;
  bool _isLoading = false;
  String? _error;

  String get _languageCode => Localizations.localeOf(context).languageCode;
  bool get _isEnglish => _languageCode == 'en';
  bool get _isFrench => _languageCode == 'fr';
  bool get _mustChangePassword => _user?['must_change_password'] == true;

  String _t(String spanish, String english, [String? french]) {
    if (_isFrench) {
      return french ?? translateUiText(english, const Locale('fr'));
    }
    return _isEnglish ? english : spanish;
  }

  String _apiError(EmployeeApiException error) {
    if (error.code == null) {
      return translateUiText(error.message, Localizations.localeOf(context));
    }
    return switch (error.code) {
      'invalid_credentials' => _t(
        'El correo o la contraseña no son correctos.',
        'The email or password is incorrect.',
        'Le courriel ou le mot de passe est incorrect.',
      ),
      'authentication_required' => _t(
        'Inicia sesión para continuar.',
        'Sign in to continue.',
        'Connectez-vous pour continuer.',
      ),
      'session_expired' => _t(
        'Tu sesión venció. Inicia sesión de nuevo.',
        'Your session expired. Sign in again.',
        'Votre session a expiré. Reconnectez-vous.',
      ),
      'invalid_password' => _t(
        'La contraseña actual no es correcta o la nueva no cumple los requisitos.',
        'Your current password is incorrect or the new password does not meet the requirements.',
        'Le mot de passe actuel est incorrect ou le nouveau ne respecte pas les exigences.',
      ),
      'password_unchanged' => _t(
        'Elige una contraseña diferente a la actual.',
        'Choose a password different from your current one.',
        'Choisissez un mot de passe différent de l’actuel.',
      ),
      'leave_request_overlap' => _t(
        'La solicitud se superpone con otra ausencia pendiente o aprobada.',
        'This request overlaps another pending or approved absence.',
        'Cette demande chevauche une autre absence en attente ou approuvée.',
      ),
      'leave_request_not_pending' => _t(
        'Solo se pueden retirar solicitudes pendientes.',
        'Only pending requests can be withdrawn.',
        'Seules les demandes en attente peuvent être retirées.',
      ),
      'invalid_leave_date' => _t(
        'Revisa las fechas seleccionadas.',
        'Review the selected dates.',
        'Vérifiez les dates sélectionnées.',
      ),
      'invalid_leave_range' => _t(
        'La fecha final no puede ser anterior a la fecha inicial.',
        'The end date cannot be before the start date.',
        'La date de fin ne peut pas précéder la date de début.',
      ),
      'past_leave_date' => _t(
        'Las vacaciones y otras ausencias deben comenzar hoy o en el futuro.',
        'Vacation and other time off must start today or later.',
        'Les vacances et autres congés doivent commencer aujourd’hui ou plus tard.',
      ),
      'invalid_leave_time' => _t(
        'Revisa las horas de inicio y fin.',
        'Review the start and end times.',
        'Vérifiez les heures de début et de fin.',
      ),
      'invalid_partial_day' => _t(
        'Una solicitud parcial debe corresponder a una sola fecha.',
        'A partial-day request must be for a single date.',
        'Une demande partielle doit porter sur une seule date.',
      ),
      'location_not_assigned' => _t(
        'Selecciona una de tus sucursales activas asignadas.',
        'Choose one of your assigned active locations.',
        'Choisissez l’un de vos établissements actifs attribués.',
      ),
      'too_many_attempts' => _t(
        'Hubo demasiados intentos. Espera un momento y vuelve a probar.',
        'Too many attempts. Wait a moment and try again.',
        'Trop de tentatives. Attendez un moment puis réessayez.',
      ),
      'internal_error' => _t(
        'No se pudo completar la solicitud. Inténtalo más tarde.',
        'The request could not be completed. Try again later.',
        'La demande n’a pas pu être traitée. Réessayez plus tard.',
      ),
      _ => translateUiText(error.message, Localizations.localeOf(context)),
    };
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      final user = await widget.api.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _user = user;
        _passwordController.clear();
      });
      if (user['must_change_password'] != true) await _refresh();
    } on EmployeeApiException catch (error) {
      if (mounted) setState(() => _error = _apiError(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _refresh() async {
    if (_user == null || _mustChangePassword) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        widget.api.shifts(),
        widget.api.leaveRequests(),
        widget.api.calendar(),
      ]);
      if (!mounted) return;
      setState(() {
        _shifts = _asMapList(results[0]);
        _leaveRequests = _asMapList(results[1]);
        final calendar = Map<String, dynamic>.from(results[2] as Map);
        _calendarEvents = _asMapList(calendar['events']);
      });
    } on EmployeeApiException catch (error) {
      if (mounted) setState(() => _error = _apiError(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.api.signOut();
    } on EmployeeApiException {
      // The token is cleared by the API client even if the request fails.
    }
    if (!mounted) return;
    setState(() {
      _user = null;
      _shifts = [];
      _leaveRequests = [];
      _calendarEvents = [];
      _selectedPage = 0;
    });
  }

  Future<void> _changeTemporaryPassword() async {
    final result = await showDialog<_PasswordChange>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PasswordChangeDialog(languageCode: _languageCode),
    );
    if (result == null) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.api.changePassword(
        currentPassword: result.currentPassword,
        newPassword: result.newPassword,
      );
      if (!mounted) return;
      setState(() {
        _user = {...?_user, 'must_change_password': false};
      });
      _showMessage(_t('Contraseña actualizada.', 'Password updated.'));
      await _refresh();
    } on EmployeeApiException catch (error) {
      if (mounted) setState(() => _error = _apiError(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _newLeaveRequest() async {
    final locations = (_user?['locations'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    if (locations.isEmpty) {
      _showMessage(
        _t(
          'Tu cuenta no tiene una sucursal activa asignada. Contacta a tu administrador.',
          'Your account has no active work location. Contact your administrator.',
        ),
      );
      return;
    }

    final request = await showDialog<_LeaveDraft>(
      context: context,
      builder: (context) => _LeaveRequestDialog(
        locations: locations,
        languageCode: _languageCode,
      ),
    );
    if (request == null) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.api.createLeaveRequest(
        locationId: request.locationId,
        leaveType: request.leaveType,
        startDate: request.startDate,
        endDate: request.endDate,
        startTime: request.startTime,
        endTime: request.endTime,
        reason: request.reason,
      );
      _showMessage(
        _t('Solicitud enviada para revisión.', 'Request sent for review.'),
      );
      await _refresh();
    } on EmployeeApiException catch (error) {
      _showMessage(_apiError(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _cancelLeaveRequest(Map<String, dynamic> request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: LocalizedText(_t('Retirar solicitud', 'Withdraw request')),
        content: LocalizedText(
          _t(
            '¿Quieres retirar esta solicitud pendiente?',
            'Do you want to withdraw this pending request?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: LocalizedText(_t('Volver', 'Keep request')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: LocalizedText(_t('Retirar', 'Withdraw')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.cancelLeaveRequest(request['id'] as int);
      _showMessage(_t('Solicitud retirada.', 'Request withdrawn.'));
      await _refresh();
    } on EmployeeApiException catch (error) {
      _showMessage(_apiError(error));
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LocalizedText(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.api.isConfigured) return _buildConfigurationError();
    if (_user == null) return _buildLogin();
    if (_mustChangePassword) return _buildPasswordSetup();
    return _buildPortal();
  }

  Widget _buildConfigurationError() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LocalizedText(
            _t(
              'La dirección del API no está configurada.',
              'The API address is not configured.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildLogin() {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF4EF), Color(0xFFF7F9F8), Color(0xFFEFF3F1)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1020),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 900) {
                      return _buildLoginCard();
                    }
                    return Row(
                      children: [
                        Expanded(child: _buildLoginWelcome()),
                        const SizedBox(width: 24),
                        Expanded(child: _buildLoginCard()),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginWelcome() {
    return Container(
      height: 470,
      padding: const EdgeInsets.all(42),
      decoration: BoxDecoration(
        color: const Color(0xFF123B34),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Brand(),
          const Spacer(),
          const _SoftIcon(icon: Icons.waving_hand_rounded),
          const SizedBox(height: 24),
          LocalizedText(
            _t('Tu trabajo, en un solo lugar.', 'Your work, in one place.'),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          LocalizedText(
            _t(
              'Consulta tus turnos, revisa tus horas y envía solicitudes de ausencia de forma segura.',
              'Review your shifts and hours, and send time-off requests securely.',
            ),
            style: const TextStyle(
              color: Color(0xFFD4E5DF),
              fontSize: 16,
              height: 1.6,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              const Icon(
                Icons.lock_outline,
                color: Color(0xFFB7E2D3),
                size: 18,
              ),
              const SizedBox(width: 8),
              LocalizedText(
                _t('Acceso personal y protegido', 'Private and secure access'),
                style: const TextStyle(color: Color(0xFFD4E5DF)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: _Brand(compact: true)),
                LanguagePicker(
                  locale: Localizations.localeOf(context),
                  onChanged: widget.onLocaleChanged,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 30),
            LocalizedText(
              _t('Bienvenido de nuevo', 'Welcome back'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: const Color(0xFF193A33),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            LocalizedText(
              _t(
                'Inicia sesión con la cuenta que te proporcionó tu empresa.',
                'Sign in with the account provided by your company.',
              ),
              style: const TextStyle(color: Color(0xFF687A73), height: 1.5),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              decoration: InputDecoration(
                labelText: _t('Correo electrónico', 'Email address'),
                prefixIcon: const Icon(Icons.mail_outline),
              ),
              onSubmitted: (_) => _signIn(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: _t('Contraseña', 'Password'),
                prefixIcon: const Icon(Icons.lock_outline),
              ),
              onSubmitted: (_) => _signIn(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _PortalNotice(message: _error!, isError: true),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _isBusy ? null : _signIn,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
              child: _isBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : LocalizedText(_t('Iniciar sesión', 'Sign in')),
            ),
            const SizedBox(height: 16),
            LocalizedText(
              _t(
                '¿No puedes entrar? Contacta a tu administrador para restablecer el acceso.',
                'Having trouble signing in? Contact your administrator to reset access.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF687A73),
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPasswordSetup() {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF4EF), Color(0xFFF7F9F8)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                  side: const BorderSide(color: Color(0xFFE3EBE7)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: _Brand(compact: true)),
                          LanguagePicker(
                            locale: Localizations.localeOf(context),
                            onChanged: widget.onLocaleChanged,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const _SoftIcon(icon: Icons.shield_outlined),
                      const SizedBox(height: 18),
                      LocalizedText(
                        _t(
                          'Crea tu contraseña personal',
                          'Create your personal password',
                        ),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      LocalizedText(
                        _t(
                          'Por seguridad, cambia la contraseña temporal antes de continuar.',
                          'For your security, change the temporary password before continuing.',
                        ),
                        style: const TextStyle(
                          color: Color(0xFF687A73),
                          height: 1.5,
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        _PortalNotice(message: _error!, isError: true),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _isBusy ? null : _changeTemporaryPassword,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: _isBusy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : LocalizedText(
                                _t('Cambiar contraseña', 'Change password'),
                              ),
                      ),
                      TextButton(
                        onPressed: _signOut,
                        child: LocalizedText(_t('Cerrar sesión', 'Sign out')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPortal() {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                extended: MediaQuery.sizeOf(context).width >= 1100,
                selectedIndex: _selectedPage,
                onDestinationSelected: (index) {
                  setState(() => _selectedPage = index);
                },
                leading: const Padding(
                  padding: EdgeInsets.fromLTRB(12, 16, 12, 28),
                  child: _Brand(compact: true),
                ),
                destinations: [
                  NavigationRailDestination(
                    icon: const Icon(Icons.space_dashboard_outlined),
                    selectedIcon: const Icon(Icons.space_dashboard),
                    label: LocalizedText(_t('Resumen', 'Overview')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.calendar_month_outlined),
                    selectedIcon: const Icon(Icons.calendar_month),
                    label: LocalizedText(_t('Calendario', 'Calendar')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.schedule_outlined),
                    selectedIcon: const Icon(Icons.schedule),
                    label: LocalizedText(_t('Mis turnos', 'My shifts')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.event_available_outlined),
                    selectedIcon: const Icon(Icons.event_available),
                    label: LocalizedText(_t('Ausencias', 'Time off')),
                  ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: _PortalNotice(message: _error!, isError: true),
                    ),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: _buildCurrentPage(),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _selectedPage,
              onDestinationSelected: (index) {
                setState(() => _selectedPage = index);
              },
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.space_dashboard_outlined),
                  selectedIcon: const Icon(Icons.space_dashboard),
                  label: _t('Resumen', 'Overview'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.calendar_month_outlined),
                  selectedIcon: const Icon(Icons.calendar_month),
                  label: _t('Calendario', 'Calendar'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.schedule_outlined),
                  selectedIcon: const Icon(Icons.schedule),
                  label: _t('Turnos', 'Shifts'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.event_available_outlined),
                  selectedIcon: const Icon(Icons.event_available),
                  label: _t('Ausencias', 'Time off'),
                ),
              ],
            ),
    );
  }

  Widget _buildTopBar() {
    final firstName = (_user?['full_name'] as String? ?? '').split(' ').first;
    final compact = MediaQuery.sizeOf(context).width < 440;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        14,
        compact ? 12 : 20,
        12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  _t('Hola, $firstName', 'Hello, $firstName'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: const Color(0xFF193A33),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                LocalizedText(
                  _t(
                    'Tu espacio personal de trabajo',
                    'Your personal work space',
                  ),
                  style: const TextStyle(color: Color(0xFF687A73)),
                ),
              ],
            ),
          ),
          if (!compact)
            IconButton(
              tooltip: _t('Actualizar', 'Refresh'),
              onPressed: _isLoading ? null : _refresh,
              icon: const Icon(Icons.refresh),
            ),
          LanguagePicker(
            locale: Localizations.localeOf(context),
            onChanged: widget.onLocaleChanged,
            compact: true,
          ),
          SizedBox(width: compact ? 2 : 8),
          IconButton(
            tooltip: _t('Cerrar sesión', 'Sign out'),
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            visualDensity: compact
                ? VisualDensity.compact
                : VisualDensity.standard,
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentPage() => switch (_selectedPage) {
    0 => _buildOverview(),
    1 => _buildCalendarPage(),
    2 => _buildShiftsPage(),
    _ => _buildLeavePage(),
  };

  String _holidayReviewReason(dynamic value) {
    final reason = value is String ? value : '';
    return switch (reason) {
      'Confirm jurisdiction-specific eligibility and any required agreement.' =>
        _t(
          'Confirma la elegibilidad y los acuerdos requeridos por la jurisdicción.',
          'Confirm jurisdiction-specific eligibility and required agreements.',
        ),
      'Historical payroll data does not cover the full statutory lookback period.' =>
        _t(
          'Faltan períodos de nómina históricos para cubrir toda la ventana legal.',
          'Historical payroll is incomplete for the statutory lookback period.',
        ),
      'The statutory holiday-pay amount could not be calculated from available data.' =>
        _t(
          'No hay datos suficientes para calcular el pago legal del feriado.',
          'There is not enough data to calculate statutory holiday pay.',
        ),
      'Select and document the permitted cash or substitute-day option where required.' => _t(
        'Selecciona y documenta el pago en efectivo o el día sustituto permitido.',
        'Select and document the legally permitted cash or substitute-day option.',
      ),
      'The holiday-work payment option has not been explicitly selected.' => _t(
        'La opción de pago por trabajar el feriado no se ha seleccionado.',
        'The holiday-work payment option has not been selected.',
      ),
      'Confirm the agreement required for a substitute paid day.' => _t(
        'Confirma el acuerdo requerido para el día sustituto pagado.',
        'Confirm the agreement required for the substitute paid day.',
      ),
      'Verify whether salary already includes holiday pay for this salaried employee.' =>
        _t(
          'Verifica si el salario anual ya incluye el pago del feriado.',
          'Verify whether annual salary already includes holiday pay.',
        ),
      'Clock-in/out elapsed time does not record unpaid breaks.' => _t(
        'El tiempo entre entrada y salida no descuenta descansos no pagados.',
        'Clock-in/out elapsed time does not subtract unpaid breaks.',
      ),
      _ => reason,
    };
  }

  Widget _buildOverview() {
    final totalHours = _shifts.fold<double>(
      0,
      (total, shift) =>
          total + ((shift['hours_worked'] as num?)?.toDouble() ?? 0),
    );
    final pendingRequests = _leaveRequests
        .where((request) => request['status'] == 'pending')
        .length;
    final upcoming = _calendarEvents
        .where(
          (event) =>
              (event['type'] == 'scheduled' || event['type'] == 'special') &&
              (event['date'] as String? ?? '').compareTo(
                    _dateKey(DateTime.now()),
                  ) >=
                  0,
        )
        .take(3)
        .toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
      children: [
        _WelcomeCard(
          name: (_user?['full_name'] as String? ?? '').split(' ').first,
          languageCode: _languageCode,
          onRequestLeave: _newLeaveRequest,
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricCard(
              icon: Icons.schedule,
              title: _t('Turnos registrados', 'Recorded shifts'),
              value: '${_shifts.length}',
              caption: _t('Últimos 100 registros', 'Latest 100 records'),
            ),
            _MetricCard(
              icon: Icons.timelapse,
              title: _t('Horas en la lista', 'Hours in this list'),
              value: totalHours.toStringAsFixed(2),
              caption: _t('Horas registradas', 'Recorded hours'),
            ),
            _MetricCard(
              icon: Icons.event_note_outlined,
              title: _t('Solicitudes pendientes', 'Pending requests'),
              value: '$pendingRequests',
              caption: _t('En revisión', 'Awaiting review'),
            ),
            if (_user?['compensation'] is Map)
              _CompensationCard(
                compensation: Map<String, dynamic>.from(
                  _user!['compensation'] as Map,
                ),
                languageCode: _languageCode,
              ),
          ],
        ),
        const SizedBox(height: 26),
        _SectionHeading(
          title: _t('Próximos turnos', 'Upcoming shifts'),
          subtitle: _t(
            'Consulta tus turnos programados y los días festivos.',
            'Review upcoming scheduled shifts and public holidays.',
          ),
          actionLabel: _t('Abrir calendario', 'Open calendar'),
          onAction: () => setState(() => _selectedPage = 1),
        ),
        const SizedBox(height: 10),
        if (upcoming.isEmpty)
          _EmptyCard(
            icon: Icons.calendar_month_outlined,
            title: _t('No hay próximos turnos', 'No upcoming shifts'),
            message: _t(
              'Los turnos y feriados aparecerán aquí cuando estén programados.',
              'Scheduled shifts and holidays will appear here.',
            ),
          )
        else
          ...upcoming.map(_calendarEventCard),
        const SizedBox(height: 24),
        _SectionHeading(
          title: _t('Tus ubicaciones', 'Your locations'),
          subtitle: _t(
            'Sucursales asociadas a tu perfil.',
            'Work locations assigned to your profile.',
          ),
        ),
        const SizedBox(height: 10),
        ..._locations.map(_locationCard),
      ],
    );
  }

  List<Map<String, dynamic>> get _locations =>
      (_user?['locations'] as List? ?? const [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  List<Map<String, dynamic>> _eventsForDate(DateTime date) {
    final key = _dateKey(date);
    return _calendarEvents
        .where((event) => event['date'] == key)
        .toList(growable: false);
  }

  String _calendarMonthLabel(DateTime month) {
    final names = _languageCode == 'fr'
        ? const [
            'janvier',
            'février',
            'mars',
            'avril',
            'mai',
            'juin',
            'juillet',
            'août',
            'septembre',
            'octobre',
            'novembre',
            'décembre',
          ]
        : _isEnglish
        ? const [
            'January',
            'February',
            'March',
            'April',
            'May',
            'June',
            'July',
            'August',
            'September',
            'October',
            'November',
            'December',
          ]
        : const [
            'Enero',
            'Febrero',
            'Marzo',
            'Abril',
            'Mayo',
            'Junio',
            'Julio',
            'Agosto',
            'Septiembre',
            'Octubre',
            'Noviembre',
            'Diciembre',
          ];
    return '${names[month.month - 1]} ${month.year}';
  }

  Widget _buildCalendarPage() {
    final firstOfMonth = DateTime.utc(
      _calendarMonth.year,
      _calendarMonth.month,
    );
    final daysInMonth = DateTime.utc(
      _calendarMonth.year,
      _calendarMonth.month + 1,
      0,
    ).day;
    final startOffset = firstOfMonth.weekday - 1;
    final weekdayLabels = _languageCode == 'fr'
        ? const ['L', 'M', 'M', 'J', 'V', 'S', 'D']
        : _isEnglish
        ? const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
        : const ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final minMonth =
        DateTime.tryParse(
          (_calendarEvents.isNotEmpty
              ? _calendarEvents.first['date'] as String? ?? ''
              : ''),
        ) ??
        DateTime.now().subtract(const Duration(days: 30));
    final maxMonth = DateTime.now().add(const Duration(days: 90));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _SectionHeading(
          title: _t('Mi calendario', 'My calendar'),
          subtitle: _t(
            'Horarios semanales, turnos especiales, feriados y ausencias.',
            'Weekly schedules, special shifts, holidays and time off.',
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE3EBE7)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: _t('Mes anterior', 'Previous month'),
                      onPressed:
                          _calendarMonth.year == minMonth.year &&
                              _calendarMonth.month <= minMonth.month
                          ? null
                          : () => setState(
                              () => _calendarMonth = DateTime(
                                _calendarMonth.year,
                                _calendarMonth.month - 1,
                              ),
                            ),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: LocalizedText(
                        _calendarMonthLabel(_calendarMonth),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF193A33),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _t('Mes siguiente', 'Next month'),
                      onPressed:
                          _calendarMonth.year == maxMonth.year &&
                              _calendarMonth.month >= maxMonth.month
                          ? null
                          : () => setState(
                              () => _calendarMonth = DateTime(
                                _calendarMonth.year,
                                _calendarMonth.month + 1,
                              ),
                            ),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final label in weekdayLabels)
                      Expanded(
                        child: Center(
                          child: LocalizedText(
                            label,
                            style: const TextStyle(
                              color: Color(0xFF687A73),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: startOffset + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.9,
                  ),
                  itemBuilder: (context, index) {
                    if (index < startOffset) return const SizedBox.shrink();
                    final date = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month,
                      index - startOffset + 1,
                    );
                    final events = _eventsForDate(date);
                    final selected =
                        _dateKey(date) == _dateKey(_selectedCalendarDate);
                    final hasHoliday = events.any(
                      (event) => event['type'] == 'holiday',
                    );
                    final hasShift = events.any(
                      (event) =>
                          event['type'] == 'scheduled' ||
                          event['type'] == 'special' ||
                          event['type'] == 'actual',
                    );
                    final hasLeave = events.any(
                      (event) => event['type'] == 'leave',
                    );
                    final hasCalendarException = events.any(
                      (event) =>
                          event['type'] == 'day_off' ||
                          event['type'] == 'closure',
                    );
                    return Material(
                      color: selected
                          ? const Color(0xFF176B58)
                          : hasCalendarException
                          ? const Color(0xFFF5EAF7)
                          : hasHoliday
                          ? const Color(0xFFFFF3DC)
                          : const Color(0xFFF7F9F8),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            setState(() => _selectedCalendarDate = date),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            LocalizedText(
                              '${date.day}',
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF193A33),
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 3,
                              children: [
                                if (hasShift)
                                  _CalendarDot(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF176B58),
                                  ),
                                if (hasHoliday)
                                  _CalendarDot(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFFC17A1A),
                                  ),
                                if (hasLeave)
                                  _CalendarDot(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF5369AA),
                                  ),
                                if (hasCalendarException)
                                  _CalendarDot(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF8A4F9E),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _CalendarLegend(
              color: const Color(0xFF176B58),
              label: _t('Turno', 'Shift'),
            ),
            _CalendarLegend(
              color: const Color(0xFFC17A1A),
              label: _t('Feriado', 'Holiday'),
            ),
            _CalendarLegend(
              color: const Color(0xFF5369AA),
              label: _t('Ausencia', 'Time off'),
            ),
            _CalendarLegend(
              color: const Color(0xFF8A4F9E),
              label: _t('Cierre o día libre', 'Closure or scheduled day off'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionHeading(
          title: _dateLabel(_selectedCalendarDate),
          subtitle: _t(
            'Eventos programados para esta fecha.',
            'Scheduled events for this date.',
          ),
        ),
        const SizedBox(height: 10),
        ..._eventsForDate(_selectedCalendarDate).map(_calendarEventCard),
        if (_eventsForDate(_selectedCalendarDate).isEmpty)
          _EmptyCard(
            icon: Icons.event_note_outlined,
            title: _t('Sin eventos', 'No events'),
            message: _t(
              'No hay turnos, feriados ni ausencias en esta fecha.',
              'There are no shifts, holidays or time off on this date.',
            ),
          ),
      ],
    );
  }

  String _dateLabel(DateTime date) {
    final weekdays = _languageCode == 'fr'
        ? const ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim']
        : _isEnglish
        ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : const ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    return '${weekdays[date.weekday - 1]} ${_dateKey(date)}';
  }

  Widget _calendarEventCard(Map<String, dynamic> event) {
    final type = event['type'] as String? ?? '';
    if (type == 'holiday') {
      return Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFF0D7A7)),
        ),
        child: ListTile(
          leading: const _SoftIcon(
            icon: Icons.celebration_outlined,
            small: true,
          ),
          title: LocalizedText(
            event['name'] as String? ?? '',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: LocalizedText(
            '${event['location_name']} · ${event['jurisdiction']}'
            '${event['requires_review'] == true ? ' · ${_t('verificar feriado', 'verify holiday')}' : ''}',
          ),
        ),
      );
    }

    if (type == 'leave') {
      final status = event['status'] as String? ?? 'pending';
      final leaveType = event['leave_type'] as String? ?? '';
      return Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFDCE2F2)),
        ),
        child: ListTile(
          leading: const _SoftIcon(
            icon: Icons.event_available_outlined,
            small: true,
          ),
          title: LocalizedText(
            '${_leaveTypeLabel(leaveType)} · ${_leaveStatusLabel(status)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: LocalizedText(
            '${_t('Ausencia', 'Time off')} · ${event['start_time'] ?? _t('Día completo', 'Full day')}'
            '${event['end_time'] == null ? '' : ' — ${event['end_time']}'}',
          ),
        ),
      );
    }

    if (type == 'closure' || type == 'day_off') {
      final isClosure = type == 'closure';
      final locationName = event['location_name'] as String?;
      final reason = event['reason'] as String?;
      return Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE7D8EC)),
        ),
        child: ListTile(
          leading: _SoftIcon(
            icon: isClosure
                ? Icons.store_mall_directory_outlined
                : Icons.event_busy_outlined,
            small: true,
          ),
          title: LocalizedText(
            isClosure
                ? _t(
                    'Cierre de empresa o sucursal',
                    'Organization or location closure',
                  )
                : _t('Día libre asignado', 'Assigned day off'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: LocalizedText(
            [
              if (locationName != null && locationName.isNotEmpty) locationName,
              if (reason != null && reason.isNotEmpty) reason,
            ].join(' · '),
          ),
        ),
      );
    }

    final isActual = type == 'actual';
    final isSpecial = type == 'special';
    final estimate = event['holiday_work_pay'] is Map
        ? Map<String, dynamic>.from(event['holiday_work_pay'] as Map)
        : null;
    final estimateAmount = estimate?['additional_gross_estimate'];
    final estimateText = estimateAmount is num
        ? '${_t('Adicional bruto estimado', 'Estimated gross add-on')}: '
              '\$${estimateAmount.toStringAsFixed(2)} CAD'
        : null;
    final premiumOnly = estimate?['additional_work_premium_estimate'];
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _SoftIcon(icon: Icons.schedule, small: true),
                const SizedBox(width: 11),
                Expanded(
                  child: LocalizedText(
                    event['location_name'] as String? ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                _StatusBadge(
                  status: isActual ? 'closed' : 'open',
                  label: isActual
                      ? _t('Registrado', 'Recorded')
                      : isSpecial
                      ? _t('Turno especial', 'Special shift')
                      : _t('Programado', 'Scheduled'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LocalizedText(
              '${event['location_name']} · ${event['timezone']}',
              style: const TextStyle(color: Color(0xFF687A73), fontSize: 12),
            ),
            const SizedBox(height: 5),
            LocalizedText(
              '${event['start_time'] ?? '—'} — ${event['end_time'] ?? _t('En curso', 'In progress')}'
              '${event['hours'] is num ? ' · ${event['hours']} h' : ''}',
            ),
            if (event['overlaps_approved_absence'] == true) ...[
              const SizedBox(height: 8),
              LocalizedText(
                _t(
                  'Este turno coincide con una ausencia aprobada. Contacta a tu manager para confirmar.',
                  'This shift overlaps approved time off. Contact your manager to confirm.',
                ),
                style: const TextStyle(
                  color: Color(0xFF9A641E),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (event['holiday_name'] is String) ...[
              const SizedBox(height: 8),
              LocalizedText(
                '${_t('Feriado trabajado', 'Holiday shift')}: ${event['holiday_name']}',
                style: const TextStyle(
                  color: Color(0xFF9A641E),
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (estimateText != null)
                LocalizedText(
                  estimateText,
                  style: const TextStyle(color: Color(0xFF35564C)),
                ),
              if (estimateText == null && premiumOnly is num && premiumOnly > 0)
                LocalizedText(
                  _t(
                    'Prima base estimada: \$${premiumOnly.toStringAsFixed(2)} CAD; total pendiente de historial de nómina.',
                    'Base premium estimate: \$${premiumOnly.toStringAsFixed(2)} CAD; total pending payroll history.',
                  ),
                  style: const TextStyle(color: Color(0xFF35564C)),
                ),
              if (estimate?['substitute_paid_day_owed_estimate'] is num)
                LocalizedText(
                  _t(
                    'Día sustituto estimado pendiente.',
                    'Estimated substitute paid day is outstanding.',
                  ),
                ),
              if (estimate?['review_required'] == true) ...[
                const SizedBox(height: 4),
                LocalizedText(
                  _t(
                    'Estimación preliminar · requiere revisión:',
                    'Preliminary estimate · review required:',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF9A641E),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                ...(estimate?['review_reasons'] as List? ?? const []).map(
                  (reason) => LocalizedText(
                    '• ${_holidayReviewReason(reason)}',
                    style: const TextStyle(
                      color: Color(0xFF9A641E),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildShiftsPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _SectionHeading(
          title: _t('Mis turnos', 'My shifts'),
          subtitle: _t(
            'Consulta tus entradas, salidas y horas registradas.',
            'Review your clock-ins, clock-outs and recorded hours.',
          ),
        ),
        const SizedBox(height: 14),
        if (_shifts.isEmpty)
          _EmptyCard(
            icon: Icons.schedule_outlined,
            title: _t('No hay turnos registrados', 'No shifts recorded'),
            message: _t(
              'Tus turnos aparecerán aquí después de fichar.',
              'Your shifts will appear here after you clock in.',
            ),
          )
        else
          ..._shifts.map(_shiftCard),
      ],
    );
  }

  Widget _shiftCard(Map<String, dynamic> shift) {
    final isOpen = shift['clocked_out_at_utc'] == null;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _SoftIcon(icon: Icons.storefront_outlined, small: true),
                const SizedBox(width: 12),
                Expanded(
                  child: LocalizedText(
                    shift['location_name'] as String? ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                _StatusBadge(
                  status: isOpen ? 'open' : 'closed',
                  label: isOpen
                      ? _t('En curso', 'In progress')
                      : _t('Completado', 'Completed'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 26,
              runSpacing: 12,
              children: [
                _DetailItem(
                  label: _t('Entrada', 'Clock-in'),
                  value: shift['clocked_in_at_local'] as String? ?? '—',
                  icon: Icons.login,
                ),
                _DetailItem(
                  label: _t('Salida', 'Clock-out'),
                  value:
                      shift['clocked_out_at_local'] as String? ??
                      _t('Turno abierto', 'Still clocked in'),
                  icon: Icons.logout,
                ),
                _DetailItem(
                  label: _t('Horas', 'Hours'),
                  value: '${shift['hours_worked']} h',
                  icon: Icons.timelapse,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _locationCard(Map<String, dynamic> location) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: ListTile(
        leading: const _SoftIcon(icon: Icons.place_outlined, small: true),
        title: LocalizedText(
          location['name'] as String? ?? '',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: LocalizedText(location['address'] as String? ?? ''),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF81928A)),
      ),
    );
  }

  Widget _buildLeavePage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _SectionHeading(
          title: _t('Ausencias', 'Time off'),
          subtitle: _t(
            'Solicita vacaciones o una ausencia y consulta su estado.',
            'Request time off and follow its status.',
          ),
          actionLabel: _t('Nueva solicitud', 'New request'),
          onAction: _newLeaveRequest,
        ),
        const SizedBox(height: 14),
        _PortalNotice(
          message: _t(
            'Para proteger tu privacidad, no incluyas información médica en las notas.',
            'For your privacy, do not include medical details in notes.',
          ),
          isError: false,
        ),
        const SizedBox(height: 14),
        if (_leaveRequests.isEmpty)
          _EmptyCard(
            icon: Icons.event_available_outlined,
            title: _t('No tienes solicitudes', 'No requests yet'),
            message: _t(
              'Tus solicitudes aparecerán aquí.',
              'Your requests will appear here.',
            ),
          )
        else
          ..._leaveRequests.map(_leaveRequestCard),
      ],
    );
  }

  Widget _leaveRequestCard(Map<String, dynamic> request) {
    final status = request['status'] as String? ?? 'pending';
    final startDate = request['start_date'] as String? ?? '';
    final endDate = request['end_date'] as String? ?? '';
    final partialStart = request['start_time'] as String?;
    final partialEnd = request['end_time'] as String?;
    final dateText = startDate == endDate
        ? _formatDate(startDate)
        : '${_formatDate(startDate)} — ${_formatDate(endDate)}';
    final partialText = partialStart == null || partialEnd == null
        ? _t('Día completo', 'Full day')
        : '${partialStart.substring(0, 5)} — ${partialEnd.substring(0, 5)}';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: LocalizedText(
                    _leaveTypeLabel(request['leave_type'] as String? ?? ''),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusBadge(status: status, label: _leaveStatusLabel(status)),
                if (status == 'pending')
                  PopupMenuButton<String>(
                    tooltip: _t('Acciones', 'Actions'),
                    onSelected: (_) => _cancelLeaveRequest(request),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'withdraw',
                        child: LocalizedText(
                          _t('Retirar solicitud', 'Withdraw request'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 7),
            LocalizedText(
              '$dateText · $partialText',
              style: const TextStyle(color: Color(0xFF35564C)),
            ),
            const SizedBox(height: 4),
            LocalizedText(
              request['location_name'] as String? ?? '',
              style: const TextStyle(color: Color(0xFF687A73), fontSize: 13),
            ),
            if ((request['reason'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              LocalizedText(request['reason'] as String),
            ],
            if (request['decision_note'] is String &&
                (request['decision_note'] as String).isNotEmpty) ...[
              const SizedBox(height: 10),
              LocalizedText(
                '${_t('Nota del revisor', 'Reviewer note')}: ${request['decision_note']}',
                style: const TextStyle(color: Color(0xFF687A73)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _leaveTypeLabel(String type) => switch (type) {
    'vacation' => _t('Vacaciones', 'Vacation'),
    'sick' => _t('Enfermedad', 'Sick leave'),
    _ => _t('Otra ausencia', 'Other time off'),
  };

  String _leaveStatusLabel(String status) => switch (status) {
    'approved' => _t('Aprobada', 'Approved'),
    'rejected' => _t('Rechazada', 'Declined'),
    'withdrawn' => _t('Retirada', 'Withdrawn'),
    _ => _t('Pendiente', 'Pending'),
  };

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 38 : 44,
          height: compact ? 38 : 44,
          decoration: BoxDecoration(
            color: const Color(0xFFDCEFE8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.schedule, color: Color(0xFF176B58)),
        ),
        if (!compact) ...[
          const SizedBox(width: 12),
          const LocalizedText(
            'PUNCH',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
        ],
      ],
    );
  }
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon({required this.icon, this.small = false});

  final IconData icon;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: small ? 40 : 54,
      height: small ? 40 : 54,
      decoration: BoxDecoration(
        color: const Color(0xFFDCEFE8),
        borderRadius: BorderRadius.circular(small ? 13 : 17),
      ),
      child: Icon(icon, color: const Color(0xFF176B58), size: small ? 20 : 27),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.name,
    required this.languageCode,
    required this.onRequestLeave,
  });

  final String name;
  final String languageCode;
  final VoidCallback onRequestLeave;

  String t(String spanish, String english) => switch (languageCode) {
    'fr' => translateUiText(english, const Locale('fr')),
    'en' => english,
    _ => spanish,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFF123B34),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 18,
        runSpacing: 18,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  t('Hola, $name 👋', 'Hello, $name 👋'),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                LocalizedText(
                  t(
                    'Aquí tienes un resumen claro de tu actividad y tus solicitudes.',
                    'Here is a clear overview of your activity and requests.',
                  ),
                  style: const TextStyle(color: Color(0xFFD4E5DF), height: 1.5),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: onRequestLeave,
            icon: const Icon(Icons.add),
            label: LocalizedText(t('Solicitar ausencia', 'Request time off')),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB7E2D3),
              foregroundColor: const Color(0xFF123B34),
              minimumSize: const Size(190, 48),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.caption,
  });

  final IconData icon;
  final String title;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 235,
      child: Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE3EBE7)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              _SoftIcon(icon: icon, small: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(
                      value,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF193A33),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    LocalizedText(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF35564C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    LocalizedText(
                      caption,
                      style: const TextStyle(
                        color: Color(0xFF81928A),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompensationCard extends StatelessWidget {
  const _CompensationCard({
    required this.compensation,
    required this.languageCode,
  });

  final Map<String, dynamic> compensation;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final annual = compensation['compensation_type'] == 'annual_salary';
    final amount = (compensation['gross_amount'] as num?)?.toDouble() ?? 0;
    final formatted = amount.toStringAsFixed(2);
    return SizedBox(
      width: 250,
      child: Card(
        elevation: 0,
        color: const Color(0xFF123B34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              const _SoftIcon(icon: Icons.payments_outlined, small: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(
                      '\$$formatted CAD${annual ? (languageCode == 'fr'
                                ? ' / an'
                                : languageCode == 'es'
                                ? ' / año'
                                : ' / year') : (languageCode == 'fr'
                                ? ' / heure'
                                : languageCode == 'es'
                                ? ' / hora'
                                : ' / hour')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    LocalizedText(
                      annual
                          ? translateUiText(
                              'Gross annual salary',
                              Locale(languageCode),
                            )
                          : translateUiText(
                              'Gross hourly rate',
                              Locale(languageCode),
                            ),
                      style: const TextStyle(
                        color: Color(0xFFD4E5DF),
                        fontSize: 12,
                      ),
                    ),
                    LocalizedText(
                      translateUiText(
                        'No tax deductions estimated',
                        Locale(languageCode),
                      ),
                      style: const TextStyle(
                        color: Color(0xFFB7E2D3),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarDot extends StatelessWidget {
  const _CalendarDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CalendarDot(color: color),
        const SizedBox(width: 6),
        LocalizedText(label, style: const TextStyle(color: Color(0xFF687A73))),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 10,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LocalizedText(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFF193A33),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              LocalizedText(
                subtitle,
                style: const TextStyle(color: Color(0xFF687A73), height: 1.4),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          OutlinedButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.arrow_forward),
            label: LocalizedText(actionLabel!),
          ),
      ],
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 205,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: const Color(0xFF176B58)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF687A73),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                LocalizedText(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'approved' || 'closed' => const Color(0xFF176B58),
      'rejected' => const Color(0xFFA44237),
      'withdrawn' => const Color(0xFF697771),
      _ => const Color(0xFF9A641E),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: LocalizedText(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PortalNotice extends StatelessWidget {
  const _PortalNotice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final foreground = isError
        ? const Color(0xFF8A352C)
        : const Color(0xFF245E4C);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFECE9) : const Color(0xFFEAF4EF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: LocalizedText(
        message,
        style: TextStyle(color: foreground, height: 1.4),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3EBE7)),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF176B58), size: 34),
          const SizedBox(height: 12),
          LocalizedText(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF687A73), height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _PasswordChange {
  const _PasswordChange(this.currentPassword, this.newPassword);

  final String currentPassword;
  final String newPassword;
}

class _PasswordChangeDialog extends StatefulWidget {
  const _PasswordChangeDialog({required this.languageCode});

  final String languageCode;

  @override
  State<_PasswordChangeDialog> createState() => _PasswordChangeDialogState();
}

class _PasswordChangeDialogState extends State<_PasswordChangeDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  String t(String es, String en, [String? fr]) {
    if (widget.languageCode == 'fr') {
      return fr ?? translateUiText(en, const Locale('fr'));
    }
    return widget.languageCode == 'en' ? en : es;
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (_current.text.isEmpty) {
      setState(
        () => _error = t(
          'Ingresa la contraseña temporal.',
          'Enter your temporary password.',
        ),
      );
      return;
    }
    if (_new.text.length < 12) {
      setState(
        () => _error = t(
          'Usa al menos 12 caracteres.',
          'Use at least 12 characters.',
        ),
      );
      return;
    }
    if (_new.text != _confirm.text) {
      setState(
        () => _error = t(
          'Las contraseñas no coinciden.',
          'Passwords do not match.',
        ),
      );
      return;
    }
    Navigator.pop(context, _PasswordChange(_current.text, _new.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText(t('Cambiar contraseña', 'Change password')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _current,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(
                labelText: t('Contraseña temporal', 'Temporary password'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _new,
              obscureText: true,
              decoration: InputDecoration(
                labelText: t(
                  'Nueva contraseña (12+ caracteres)',
                  'New password (12+ characters)',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: InputDecoration(
                labelText: t(
                  'Confirmar nueva contraseña',
                  'Confirm new password',
                ),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: LocalizedText(
                  _error!,
                  style: const TextStyle(color: Color(0xFF9A3E32)),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: LocalizedText(t('Cancelar', 'Cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: LocalizedText(t('Guardar', 'Save')),
        ),
      ],
    );
  }
}

class _LeaveDraft {
  const _LeaveDraft({
    required this.locationId,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.startTime,
    required this.endTime,
    required this.reason,
  });

  final int locationId;
  final String leaveType;
  final String startDate;
  final String endDate;
  final String? startTime;
  final String? endTime;
  final String? reason;
}

class _LeaveRequestDialog extends StatefulWidget {
  const _LeaveRequestDialog({
    required this.locations,
    required this.languageCode,
  });

  final List<Map<String, dynamic>> locations;
  final String languageCode;

  @override
  State<_LeaveRequestDialog> createState() => _LeaveRequestDialogState();
}

class _LeaveRequestDialogState extends State<_LeaveRequestDialog> {
  final _reason = TextEditingController();
  late int _locationId = widget.locations.first['id'] as int;
  String _type = 'vacation';
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _partialDay = false;
  String? _error;

  bool get _isEnglish => widget.languageCode == 'en';
  String t(String es, String en, [String? fr]) {
    if (widget.languageCode == 'fr') {
      return fr ?? translateUiText(en, const Locale('fr'));
    }
    return _isEnglish ? en : es;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return t('Seleccionar fecha', 'Select date');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _timeLabel(TimeOfDay? time) {
    if (time == null) return t('Elegir hora', 'Choose time');
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = start
        ? (_startDate ?? DateTime.now())
        : (_endDate ?? _startDate ?? DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: Locale(widget.languageCode),
    );
    if (date == null) return;
    setState(() {
      if (start) {
        _startDate = date;
        if (_endDate == null || _endDate!.isBefore(date)) _endDate = date;
      } else {
        _endDate = date;
      }
      _error = null;
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final time = await showTimePicker(
      context: context,
      initialTime: start
          ? (_startTime ?? const TimeOfDay(hour: 9, minute: 0))
          : (_endTime ?? const TimeOfDay(hour: 17, minute: 0)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null) return;
    setState(() {
      if (start) {
        _startTime = time;
      } else {
        _endTime = time;
      }
      _error = null;
    });
  }

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  String _dateValue(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _timeValue(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  void _submit() {
    if (_startDate == null || _endDate == null) {
      setState(() => _error = t('Selecciona las fechas.', 'Select the dates.'));
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      setState(
        () => _error = t(
          'La fecha final debe ser posterior.',
          'End date must be after start date.',
        ),
      );
      return;
    }
    if (_partialDay) {
      if (_startDate != _endDate) {
        setState(
          () => _error = t(
            'Una solicitud parcial debe ser de un solo día.',
            'A partial-day request must be for one day.',
          ),
        );
        return;
      }
      if (_startTime == null || _endTime == null) {
        setState(
          () => _error = t(
            'Selecciona las horas de inicio y fin.',
            'Select start and end times.',
          ),
        );
        return;
      }
      if (_minutes(_endTime!) <= _minutes(_startTime!)) {
        setState(
          () => _error = t(
            'La hora de fin debe ser posterior.',
            'End time must be later.',
          ),
        );
        return;
      }
    }

    Navigator.pop(
      context,
      _LeaveDraft(
        locationId: _locationId,
        leaveType: _type,
        startDate: _dateValue(_startDate!),
        endDate: _dateValue(_endDate!),
        startTime: _partialDay ? _timeValue(_startTime!) : null,
        endTime: _partialDay ? _timeValue(_endTime!) : null,
        reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText(t('Nueva solicitud', 'New request')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: InputDecoration(
                  labelText: t('Tipo de ausencia', 'Request type'),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'vacation',
                    child: LocalizedText(t('Vacaciones', 'Vacation')),
                  ),
                  DropdownMenuItem(
                    value: 'sick',
                    child: LocalizedText(t('Enfermedad', 'Sick leave')),
                  ),
                  DropdownMenuItem(
                    value: 'other',
                    child: LocalizedText(t('Otra ausencia', 'Other time off')),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _locationId,
                decoration: InputDecoration(
                  labelText: t('Sucursal para revisión', 'Location for review'),
                ),
                items: widget.locations
                    .map(
                      (location) => DropdownMenuItem<int>(
                        value: location['id'] as int,
                        child: LocalizedText(location['name'] as String),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _locationId = value);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _pickDate(start: true),
                icon: const Icon(Icons.calendar_today_outlined),
                label: LocalizedText(
                  '${t('Desde', 'From')}: ${_dateLabel(_startDate)}',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _pickDate(start: false),
                icon: const Icon(Icons.event_outlined),
                label: LocalizedText(
                  '${t('Hasta', 'Through')}: ${_dateLabel(_endDate)}',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _partialDay,
                title: LocalizedText(t('Solo parte del día', 'Part of a day')),
                subtitle: LocalizedText(
                  t('Para una sola fecha', 'For one date'),
                ),
                onChanged: (value) {
                  setState(() {
                    _partialDay = value;
                    if (value && _startDate != null) _endDate = _startDate;
                    if (!value) {
                      _startTime = null;
                      _endTime = null;
                    }
                  });
                },
              ),
              if (_partialDay) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(start: true),
                        child: LocalizedText(
                          '${t('Inicio', 'Start')}: ${_timeLabel(_startTime)}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(start: false),
                        child: LocalizedText(
                          '${t('Fin', 'End')}: ${_timeLabel(_endTime)}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _reason,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: t('Nota (opcional)', 'Note (optional)'),
                  hintText: t(
                    'No incluyas información médica.',
                    'Do not include medical details.',
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LocalizedText(
                    _error!,
                    style: const TextStyle(color: Color(0xFF9A3E32)),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: LocalizedText(t('Cancelar', 'Cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: LocalizedText(t('Enviar solicitud', 'Submit request')),
        ),
      ],
    );
  }
}
