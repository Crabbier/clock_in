import 'dart:async';

import '../../l10n/ui_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/admin_api.dart';
import '../../data/payroll_file_download.dart';
import '../../location/address_geocoding_service.dart';
import '../../l10n/language_picker.dart';
import '../../theme/app_palette.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_navigation_rail.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    required this.api,
    required this.locale,
    required this.onLocaleChanged,
    super.key,
  });

  final AdminApi api;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _locations = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _shifts = [];
  List<Map<String, dynamic>> _leaveRequests = [];
  Map<String, dynamic> _locationValidationPolicy = const {};
  List<Map<String, dynamic>> _calendarEvents = [];
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int? _calendarLocationFilter;
  int _selectedPage = 0;
  int _payrollReloadKey = 0;
  int _shiftDataRevision = 0;
  int? _shiftLocationFilter;
  String _shiftStatus = 'all';
  String _leaveStatus = 'pending';
  bool _isBusy = false;
  bool _isLoading = false;
  String? _error;

  bool get _isAdmin => _user?['role'] == 'admin';
  List<Map<String, dynamic>> get _activeLocations =>
      _locations.where((location) => location['is_active'] == true).toList();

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
      await _refresh();
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _refresh() async {
    if (_user == null) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        widget.api.locations(),
        widget.api.employees(),
        widget.api.shifts(
          locationId: _shiftLocationFilter,
          status: _shiftStatus,
        ),
        widget.api.leaveRequests(status: _leaveStatus),
        widget.api.locationValidationPolicy(),
      ]);
      if (!mounted) return;
      setState(() {
        _locations = results[0];
        _employees = results[1];
        _shifts = results[2];
        _leaveRequests = results[3];
        _locationValidationPolicy = results[4] as Map<String, dynamic>;
        _shiftDataRevision++;
      });
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshCurrentPage() async {
    if (_selectedPage == 5) {
      setState(() => _payrollReloadKey++);
      return;
    }
    await _refresh();
  }

  Future<void> _signOut() async {
    try {
      await widget.api.signOut();
    } on AdminApiException {
      // The token is cleared by the API client even if the request fails.
    }
    if (!mounted) return;
    setState(() {
      _user = null;
      _locations = [];
      _employees = [];
      _shifts = [];
      _leaveRequests = [];
      _selectedPage = 0;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LocalizedText(message)));
  }

  Future<void> _createOrEditLocation({Map<String, dynamic>? location}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _LocationEditor(
        location: location,
        locationValidationAvailable:
            _locationValidationPolicy['available'] == true,
        clockInPhotoAvailable:
            _locationValidationPolicy['clock_in_photo_available'] == true,
      ),
    );
    if (result == null) return;
    try {
      if (location == null) {
        await widget.api.createLocation(result);
        _showMessage('Sucursal creada.');
      } else {
        await widget.api.updateLocation(location['id'] as int, result);
        _showMessage('Sucursal actualizada.');
      }
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _saveOrganizationLocationPolicy(bool required) async {
    try {
      final policy = await widget.api.updateLocationValidationPolicy(
        isRequired: required,
      );
      if (!mounted) return;
      setState(() => _locationValidationPolicy = policy);
      _showMessage('Política de validación de ubicación actualizada.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _saveOrganizationClockInPhotoPolicy(bool required) async {
    try {
      final response = await widget.api.updateClockInPhotoPolicy(
        isRequired: required,
      );
      if (!mounted) return;
      setState(() {
        _locationValidationPolicy = {
          ..._locationValidationPolicy,
          'clock_in_photo_available': response['available'],
          'organization_clock_in_photo_required':
              response['organization_required'],
        };
      });
      _showMessage('Clock-in photo policy updated.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _editEmployeeLocationValidation(
    Map<String, dynamic> employee,
  ) async {
    final employeeId = employee['id'] as int;
    Map<String, dynamic> policy;
    try {
      policy = await widget.api.employeeLocationValidationPolicy(employeeId);
    } on AdminApiException catch (error) {
      _showMessage(error.message);
      return;
    }
    if (!mounted) return;
    final selection = await showDialog<String>(
      context: context,
      builder: (context) => _EmployeeLocationValidationDialog(
        employeeName: employee['full_name'] as String? ?? '',
        locations: (policy['locations'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(),
        locale: widget.locale,
      ),
    );
    if (selection == null) return;
    final required = switch (selection) {
      'required' => true,
      'not_required' => false,
      _ => null,
    };
    try {
      await widget.api.updateEmployeeLocationValidationPolicy(
        employeeId: employeeId,
        isRequired: required,
      );
      _showMessage('Validación de ubicación del empleado actualizada.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _loadScheduleCalendar() async {
    if (_locationValidationPolicy['schedule_calendar_available'] == false) {
      return;
    }
    setState(() => _isLoading = true);
    try {
      final firstOfMonth = DateTime(_calendarMonth.year, _calendarMonth.month);
      final gridStart = firstOfMonth.subtract(
        Duration(days: firstOfMonth.weekday - 1),
      );
      final gridEnd = gridStart.add(const Duration(days: 41));
      final events = await widget.api.scheduleCalendar(
        from: _calendarDateString(gridStart),
        to: _calendarDateString(gridEnd),
        locationId: _calendarLocationFilter,
      );
      if (!mounted) return;
      setState(() => _calendarEvents = events);
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _calendarDateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _moveCalendarMonth(int amount) {
    setState(() {
      _calendarMonth = DateTime(
        _calendarMonth.year,
        _calendarMonth.month + amount,
      );
    });
    _loadScheduleCalendar();
  }

  Future<void> _createEmployee() async {
    if (_activeLocations.isEmpty) {
      _showMessage('Primero crea y activa una sucursal.');
      return;
    }
    final result = await showDialog<_NewEmployee>(
      context: context,
      builder: (context) => _EmployeeEditor(locations: _activeLocations),
    );
    if (result == null) return;

    try {
      final response = await widget.api.createEmployee(
        fullName: result.name,
        locationIds: result.locationIds,
      );
      await _showTemporaryPin(
        response['temporary_pin'] as String,
        title: 'Empleado creado',
      );
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _resetPin(Map<String, dynamic> employee) async {
    final confirmed = await _confirm(
      title: 'Restablecer código',
      message:
          'El código actual de ${employee['full_name']} dejará de funcionar. ¿Quieres generar uno nuevo?',
      confirmLabel: 'Generar código',
    );
    if (!confirmed) return;
    try {
      final pin = await widget.api.resetEmployeePin(employee['id'] as int);
      await _showTemporaryPin(pin, title: 'Nuevo código');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _manageEmployeePortalAccess(
    Map<String, dynamic> employee,
  ) async {
    final employeeId = employee['id'] as int;
    if (employee['has_portal_account'] == true) {
      final confirmed = await _confirm(
        title: 'Restablecer contraseña del portal',
        message:
            'La contraseña actual de ${employee['full_name']} dejará de funcionar y sus sesiones abiertas se cerrarán.',
        confirmLabel: 'Generar contraseña temporal',
      );
      if (!confirmed) return;
      try {
        final password = await widget.api.resetEmployeePortalPassword(
          employeeId,
        );
        await _showTemporaryCredential(
          password,
          title: 'Acceso restablecido',
          description:
              'La contraseña temporal solo se muestra ahora. El empleado tendrá que cambiarla al iniciar sesión.',
          label: 'Contraseña temporal',
        );
      } on AdminApiException catch (error) {
        _showMessage(error.message);
      }
      return;
    }

    final email = await showDialog<String>(
      context: context,
      builder: (context) => _EmployeePortalAccountDialog(
        employeeName: employee['full_name'] as String? ?? '',
      ),
    );
    if (email == null) return;
    try {
      final response = await widget.api.createEmployeePortalAccount(
        employeeId: employeeId,
        email: email,
      );
      await _showTemporaryCredential(
        response['temporary_password'] as String,
        title: 'Acceso al portal creado',
        description:
            'Entrega esta contraseña temporal al empleado de forma segura. Tendrá que cambiarla en el primer inicio de sesión.',
        label: 'Contraseña temporal',
      );
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _reviewLeaveRequest(
    Map<String, dynamic> request,
    String decision,
  ) async {
    final note = await showDialog<String>(
      context: context,
      builder: (context) => _LeaveDecisionDialog(decision: decision),
    );
    if (note == null) return;
    try {
      await widget.api.decideLeaveRequest(
        id: request['id'] as int,
        decision: decision,
        note: note.isEmpty ? null : note,
      );
      _showMessage(
        decision == 'approved' ? 'Solicitud aprobada.' : 'Solicitud rechazada.',
      );
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _toggleEmployee(Map<String, dynamic> employee) async {
    final isActive = employee['is_active'] == true;
    final confirmed = await _confirm(
      title: isActive ? 'Desactivar empleado' : 'Activar empleado',
      message: isActive
          ? 'El código de ${employee['full_name']} dejará de funcionar.'
          : 'El código de ${employee['full_name']} volverá a funcionar.',
      confirmLabel: isActive ? 'Desactivar' : 'Activar',
    );
    if (!confirmed) return;
    try {
      await widget.api.updateEmployee(employee['id'] as int, {
        'is_active': !isActive,
      });
      _showMessage(isActive ? 'Empleado desactivado.' : 'Empleado activado.');
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _editEmployeeLocations(Map<String, dynamic> employee) async {
    final currentLocations = (employee['locations'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => item['id'])
        .whereType<int>()
        .toList();
    final selected = await showDialog<List<int>>(
      context: context,
      builder: (context) => _EmployeeLocationsEditor(
        name: employee['full_name'] as String? ?? '',
        locations: _activeLocations,
        selectedIds: currentLocations,
      ),
    );
    if (selected == null) return;
    try {
      await widget.api.updateEmployee(employee['id'] as int, {
        'location_ids': selected,
      });
      _showMessage('Sucursales del empleado actualizadas.');
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _editEmployeeEmployment(Map<String, dynamic> employee) async {
    try {
      final employment = await widget.api.employeeEmployment(
        employee['id'] as int,
      );
      if (!mounted) return;
      final employmentChanges = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => _EmployeeEmploymentEditor(
          employment: employment,
          locations: _activeLocations,
        ),
      );
      if (employmentChanges == null) return;
      await widget.api.saveEmployeeEmployment(
        employee['id'] as int,
        employmentChanges,
      );
      await _refresh();
      _showMessage('Perfil, compensación y horario actualizados.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _importEmployeePayHistory(Map<String, dynamic> employee) async {
    final csv = await showDialog<String>(
      context: context,
      builder: (context) => const _PayHistoryImportDialog(),
    );
    if (csv == null) return;
    try {
      final rows = _parsePayHistoryCsv(csv);
      if (rows.isEmpty) {
        _showMessage('No se encontraron filas de historial válidas.');
        return;
      }
      final imported = await widget.api.importEmployeePayHistory(
        employee['id'] as int,
        rows,
      );
      _showMessage('$imported períodos de nómina registrados.');
    } on FormatException catch (error) {
      _showMessage(error.message);
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  List<Map<String, dynamic>> _parsePayHistoryCsv(String csv) {
    final rows = <Map<String, dynamic>>[];
    final lines = csv
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    for (final line in lines) {
      if (line.toLowerCase().startsWith('period_start,')) continue;
      final cells = line.split(',').map((cell) => cell.trim()).toList();
      if (cells.length != 5) {
        throw const FormatException(
          'Cada fila CSV debe tener 5 columnas: inicio, fin, salario regular, vacaciones y días pagados.',
        );
      }
      final wages = double.tryParse(cells[2]);
      final vacationPay = double.tryParse(cells[3]);
      final paidDays = double.tryParse(cells[4]);
      if (wages == null || vacationPay == null || paidDays == null) {
        throw const FormatException(
          'Los importes y días del CSV deben ser números.',
        );
      }
      rows.add({
        'period_start': cells[0],
        'period_end': cells[1],
        'regular_wages': wages,
        'vacation_pay': vacationPay,
        'paid_days': paidDays,
      });
    }
    return rows;
  }

  Future<void> _scheduleSpecialShift(Map<String, dynamic> employee) async {
    final assigned = (employee['locations'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => row['id'])
        .whereType<int>()
        .toSet();
    final employeeLocations = _activeLocations
        .where((location) => assigned.contains(location['id']))
        .toList();
    if (employeeLocations.isEmpty) {
      _showMessage('Asigna al empleado a una sucursal activa primero.');
      return;
    }
    final shift = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) =>
          _SpecialShiftDialog(employeeLocations: employeeLocations),
    );
    if (shift == null) return;
    try {
      await widget.api.createEmployeeSpecialShift(employee['id'] as int, shift);
      _showMessage('Turno especial programado.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _manageSpecialShifts(Map<String, dynamic> employee) async {
    try {
      final employment = await widget.api.employeeEmployment(
        employee['id'] as int,
      );
      final shifts = (employment['special_shifts'] as List? ?? const [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .where((shift) => shift['status'] == 'scheduled')
          .toList();
      if (!mounted) return;
      final id = await showDialog<int>(
        context: context,
        builder: (context) => _SpecialShiftListDialog(
          employeeName: employee['full_name'] as String? ?? '',
          shifts: shifts,
        ),
      );
      if (id == null) return;
      final confirmed = await _confirm(
        title: 'Cancelar turno especial',
        message:
            'El turno especial seleccionado dejará de aparecer en el calendario.',
        confirmLabel: 'Cancelar turno',
      );
      if (!confirmed) return;
      await widget.api.cancelEmployeeSpecialShift(employee['id'] as int, id);
      _showMessage('Turno especial cancelado.');
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _adjustShift(Map<String, dynamic> shift) async {
    final result = await showDialog<_ShiftAdjustment>(
      context: context,
      builder: (context) => _ShiftAdjustmentEditor(shift: shift),
    );
    if (result == null) return;
    try {
      await widget.api.adjustShift(
        id: shift['id'] as int,
        clockedInAt: result.clockedInAt,
        clockedOutAt: result.clockedOutAt,
        reason: result.reason,
      );
      _showMessage('Turno corregido y cambio registrado en la auditoría.');
      await _refresh();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _showAdjustments(Map<String, dynamic> shift) async {
    try {
      final changes = await widget.api.shiftAdjustments(shift['id'] as int);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const LocalizedText('Historial de correcciones'),
          content: SizedBox(
            width: 520,
            child: changes.isEmpty
                ? const LocalizedText(
                    'Este turno todavía no tiene correcciones.',
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: changes.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final change = changes[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: LocalizedText(change['reason'] as String? ?? ''),
                        subtitle: LocalizedText(
                          'Por ${change['changed_by'] ?? '—'} · '
                          '${_formatUtc(change['created_at_utc'])}',
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const LocalizedText('Cerrar'),
            ),
          ],
        ),
      );
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _showTemporaryPin(String pin, {required String title}) async {
    await _showTemporaryCredential(
      pin,
      title: title,
      description:
          'Este código solo se muestra ahora. Compártelo con el empleado de forma segura.',
      label: 'Código de empleado',
    );
  }

  Future<void> _showTemporaryCredential(
    String credential, {
    required String title,
    required String description,
    required String label,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: LocalizedText(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalizedText(description),
            const SizedBox(height: 18),
            LocalizedText(
              label,
              style: const TextStyle(color: AppPalette.textMuted),
            ),
            const SizedBox(height: 4),
            SelectableText(
              credential,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: credential));
              if (context.mounted) Navigator.pop(context);
              _showMessage('Código copiado.');
            },
            icon: const Icon(Icons.copy),
            label: const LocalizedText('Copiar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const LocalizedText('Listo'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: LocalizedText(title),
            content: LocalizedText(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const LocalizedText('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: LocalizedText(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.api.isConfigured) return const _ApiConfigurationMessage();
    if (_user == null) return _buildLogin();
    return _buildWorkspace();
  }

  Widget _buildLogin() {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: AppPalette.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Form(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _AdminBrand(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: LanguagePicker(
                          locale: widget.locale,
                          onChanged: widget.onLocaleChanged,
                          compact: true,
                        ),
                      ),
                      const SizedBox(height: 28),
                      LocalizedText(
                        'Panel de administración',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const LocalizedText(
                        'Inicia sesión con tu cuenta de trabajo.',
                        style: TextStyle(color: AppPalette.textMuted),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        decoration: InputDecoration(
                          labelText: translateUiText(
                            'Correo electrónico',
                            Localizations.localeOf(context),
                          ),
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _signIn(),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: translateUiText(
                            'Contraseña',
                            Localizations.localeOf(context),
                          ),
                          prefixIcon: Icon(Icons.lock_outline),
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _signIn(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        _InlineNotice(message: _error!, isError: true),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _isBusy ? null : _signIn,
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
                            : const LocalizedText('Iniciar sesión'),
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

  Widget _buildWorkspace() {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 820;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (isWide)
              AppNavigationRail(
                extended: width >= 1100,
                selectedIndex: _selectedPage,
                onDestinationSelected: (index) {
                  setState(() => _selectedPage = index);
                  if (index == 2) {
                    _loadScheduleCalendar();
                  } else if (index == 3 || index == 4) {
                    _refresh();
                  }
                },
                destinations: [
                  AppNavigationItem(
                    icon: Icons.badge_outlined,
                    selectedIcon: Icons.badge,
                    label: LocalizedText('Empleados'),
                  ),
                  AppNavigationItem(
                    icon: Icons.store_outlined,
                    selectedIcon: Icons.store,
                    label: LocalizedText('Sucursales'),
                  ),
                  AppNavigationItem(
                    icon: Icons.calendar_month_outlined,
                    selectedIcon: Icons.calendar_month,
                    label: LocalizedText('Calendario'),
                  ),
                  AppNavigationItem(
                    icon: Icons.schedule_outlined,
                    selectedIcon: Icons.schedule,
                    label: LocalizedText('Turnos'),
                  ),
                  AppNavigationItem(
                    icon: Icons.event_available_outlined,
                    selectedIcon: Icons.event_available,
                    label: LocalizedText('Ausencias'),
                  ),
                  if (_isAdmin)
                    const AppNavigationItem(
                      icon: Icons.payments_outlined,
                      selectedIcon: Icons.payments,
                      label: LocalizedText('Nómina'),
                    ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: AppPalette.border),
                      ),
                    ),
                    child: _buildTopBar(),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: _InlineNotice(message: _error!, isError: true),
                    ),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: _refreshCurrentPage,
                            child: _buildSelectedPage(),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isWide
          ? null
          : AppBottomNavigationBar(
              selectedIndex: _selectedPage,
              onDestinationSelected: (index) {
                setState(() => _selectedPage = index);
                if (index == 2) {
                  _loadScheduleCalendar();
                } else if (index == 3 || index == 4) {
                  _refresh();
                }
              },
              destinations: [
                AppNavigationItem(
                  icon: Icons.badge_outlined,
                  selectedIcon: Icons.badge,
                  label: LocalizedText('Empleados'),
                ),
                AppNavigationItem(
                  icon: Icons.store_outlined,
                  selectedIcon: Icons.store,
                  label: LocalizedText('Sucursales'),
                ),
                AppNavigationItem(
                  icon: Icons.calendar_month_outlined,
                  selectedIcon: Icons.calendar_month,
                  label: LocalizedText('Calendario'),
                ),
                AppNavigationItem(
                  icon: Icons.schedule_outlined,
                  selectedIcon: Icons.schedule,
                  label: LocalizedText('Turnos'),
                ),
                AppNavigationItem(
                  icon: Icons.event_available_outlined,
                  selectedIcon: Icons.event_available,
                  label: LocalizedText('Ausencias'),
                ),
                if (_isAdmin)
                  const AppNavigationItem(
                    icon: Icons.payments_outlined,
                    selectedIcon: Icons.payments,
                    label: LocalizedText('Nómina'),
                  ),
              ],
            ),
    );
  }

  Widget _buildTopBar() {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final title = switch (_selectedPage) {
      0 => 'Empleados',
      1 => 'Sucursales',
      2 => 'Calendario',
      3 => 'Turnos',
      5 => 'Nómina',
      _ => 'Ausencias',
    };
    final account = LocalizedText(
      '${_user?['email']} · ${translateUiText(_isAdmin ? 'Administrador' : 'Manager', widget.locale)}',
      style: const TextStyle(color: AppPalette.textMuted),
      overflow: TextOverflow.ellipsis,
    );
    final pageTitle = LocalizedText(
      title,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: AppPalette.text,
        fontWeight: FontWeight.w700,
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          IconButton(
            tooltip: translateUiText(
              'Actualizar',
              Localizations.localeOf(context),
            ),
            onPressed: _isLoading ? null : _refreshCurrentPage,
            icon: const Icon(Icons.refresh),
          ),
        LanguagePicker(
          locale: widget.locale,
          onChanged: widget.onLocaleChanged,
          compact: true,
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: translateUiText(
            'Cerrar sesión',
            Localizations.localeOf(context),
          ),
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 24,
        12,
        compact ? 12 : 20,
        12,
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppLogo(variant: AppLogoVariant.markNavy, height: 30),
                    const Spacer(),
                    actions,
                  ],
                ),
                const SizedBox(height: 8),
                pageTitle,
                account,
              ],
            )
          : Row(
              children: [
                if (MediaQuery.sizeOf(context).width < 820) ...[
                  const AppLogo(variant: AppLogoVariant.markNavy, height: 32),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [pageTitle, account],
                  ),
                ),
                actions,
              ],
            ),
    );
  }

  Widget _buildSelectedPage() {
    return switch (_selectedPage) {
      0 => _buildEmployeesPage(),
      1 => _buildLocationsPage(),
      2 => _buildScheduleCalendarPage(),
      3 => _buildShiftsPage(),
      5 => _PayrollPage(
        api: widget.api,
        locale: widget.locale,
        reloadKey: _payrollReloadKey,
        available:
            _locationValidationPolicy['payroll_export_available'] == true &&
            _locationValidationPolicy['daily_gross_estimates_available'] ==
                true,
        onMessage: _showMessage,
      ),
      _ => _buildLeaveRequestsPage(),
    };
  }

  Widget _buildEmployeesPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
      children: [
        _buildSummaryCards(),
        const SizedBox(height: 20),
        _buildSectionHeader(
          'Equipo',
          'Los códigos se muestran una sola vez al crearlos o restablecerlos.',
          action: FilledButton.icon(
            onPressed: _createEmployee,
            icon: const Icon(Icons.person_add_alt_1),
            label: const LocalizedText('Añadir empleado'),
          ),
        ),
        if (_isAdmin &&
            _locationValidationPolicy['daily_gross_estimates_available'] !=
                true) ...[
          const SizedBox(height: 10),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: LocalizedText(
                'Daily gross estimates are not included in the current plan.',
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_employees.isEmpty)
          const _EmptyState(
            icon: Icons.badge_outlined,
            title: 'Todavía no hay empleados',
            message: 'Añade un empleado y asígnalo a una o más sucursales.',
          )
        else
          ..._employees.map(_employeeCard),
      ],
    );
  }

  Widget _buildSummaryCards() {
    final activeEmployees = _employees
        .where((employee) => employee['is_active'] == true)
        .length;
    final openShifts = _employees
        .where((employee) => employee['has_open_shift'] == true)
        .length;
    final activeLocations = _activeLocations.length;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _SummaryCard(
          label: 'Empleados activos',
          value: '$activeEmployees',
          icon: Icons.people_alt_outlined,
        ),
        _SummaryCard(
          label: 'Turnos abiertos',
          value: '$openShifts',
          icon: Icons.timelapse,
        ),
        _SummaryCard(
          label: 'Sucursales activas',
          value: '$activeLocations',
          icon: Icons.storefront_outlined,
        ),
      ],
    );
  }

  Widget _employeeCard(Map<String, dynamic> employee) {
    final active = employee['is_active'] == true;
    final hasPortalAccount = employee['has_portal_account'] == true;
    final portalEmail = employee['portal_email'] as String?;
    final grossAmount = (employee['gross_amount'] as num?)?.toDouble();
    final compensationType = employee['compensation_type'] as String?;
    final locale = widget.locale;
    final isFrench = locale.languageCode == 'fr';
    final isSpanish = locale.languageCode == 'es';
    final compensationLabel = !_isAdmin
        ? translateUiText('Pago privado', locale)
        : grossAmount == null
        ? translateUiText('Pago sin configurar', locale)
        : compensationType == 'annual_salary'
        ? '\$${grossAmount.toStringAsFixed(2)} CAD / ${isFrench
              ? 'an'
              : isSpanish
              ? 'año'
              : 'year'}'
        : '\$${grossAmount.toStringAsFixed(2)} CAD / ${isFrench
              ? 'heure'
              : isSpanish
              ? 'hora'
              : 'hour'}';
    final locations = (employee['locations'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => item['name'] as String? ?? '')
        .where((name) => name.isNotEmpty)
        .join(', ');
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppPalette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: active ? AppPalette.tealSoft : AppPalette.canvas,
            child: LocalizedText(
              (employee['full_name'] as String? ?? '?')
                  .trim()
                  .characters
                  .first
                  .toUpperCase(),
              style: const TextStyle(
                color: AppPalette.tealDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          title: LocalizedText(
            employee['full_name'] as String? ?? '',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: LocalizedText(
            '$locations\n${translateUiText(active ? 'Activo' : 'Inactivo', locale)}'
            '${employee['has_open_shift'] == true ? ' · ${translateUiText('Turno abierto', locale)}' : ''}\n'
            '$compensationLabel\n'
            '${hasPortalAccount ? '${translateUiText('Portal', locale)}: ${portalEmail ?? translateUiText('Activo', locale)}' : translateUiText('Sin acceso al portal', locale)}',
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            tooltip: translateUiText(
              'Acciones',
              Localizations.localeOf(context),
            ),
            onSelected: (action) {
              if (action == 'pin') _resetPin(employee);
              if (action == 'status' && _isAdmin) _toggleEmployee(employee);
              if (action == 'locations') _editEmployeeLocations(employee);
              if (action == 'location_validation' && _isAdmin) {
                _editEmployeeLocationValidation(employee);
              }
              if (action == 'employment' && _isAdmin) {
                _editEmployeeEmployment(employee);
              }
              if (action == 'pay_history' && _isAdmin) {
                _importEmployeePayHistory(employee);
              }
              if (action == 'special_shift' && _isAdmin) {
                _scheduleSpecialShift(employee);
              }
              if (action == 'manage_special_shifts' && _isAdmin) {
                _manageSpecialShifts(employee);
              }
              if (action == 'portal' && _isAdmin) {
                _manageEmployeePortalAccess(employee);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'locations',
                child: ListTile(
                  leading: Icon(Icons.store_mall_directory_outlined),
                  title: LocalizedText('Editar sucursales'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (_isAdmin && _locationValidationPolicy['available'] == true)
                const PopupMenuItem(
                  value: 'location_validation',
                  child: ListTile(
                    leading: Icon(Icons.location_searching_outlined),
                    title: LocalizedText('Validación de ubicación'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (_isAdmin)
                const PopupMenuItem(
                  value: 'employment',
                  child: ListTile(
                    leading: Icon(Icons.edit_note_outlined),
                    title: LocalizedText('Editar perfil, pago y horario'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (_isAdmin)
                const PopupMenuItem(
                  value: 'special_shift',
                  child: ListTile(
                    leading: Icon(Icons.event_available_outlined),
                    title: LocalizedText('Programar turno especial'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (_isAdmin)
                const PopupMenuItem(
                  value: 'manage_special_shifts',
                  child: ListTile(
                    leading: Icon(Icons.event_busy_outlined),
                    title: LocalizedText('Cancelar turno especial'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (_isAdmin)
                const PopupMenuItem(
                  value: 'pay_history',
                  child: ListTile(
                    leading: Icon(Icons.upload_file_outlined),
                    title: LocalizedText('Importar historial de nómina'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              const PopupMenuItem(
                value: 'pin',
                child: ListTile(
                  leading: Icon(Icons.password),
                  title: LocalizedText('Restablecer código'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (_isAdmin)
                PopupMenuItem(
                  value: 'portal',
                  child: ListTile(
                    leading: Icon(
                      hasPortalAccount
                          ? Icons.lock_reset_outlined
                          : Icons.person_add_alt_1,
                    ),
                    title: LocalizedText(
                      hasPortalAccount
                          ? 'Restablecer acceso al portal'
                          : 'Crear acceso al portal',
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              if (_isAdmin)
                PopupMenuItem(
                  value: 'status',
                  child: ListTile(
                    leading: Icon(active ? Icons.person_off : Icons.person),
                    title: LocalizedText(active ? 'Desactivar' : 'Activar'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationsPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _buildSectionHeader(
          'Sucursales',
          'El GPS identifica la sucursal; cada empleado solo puede fichar en las asignadas.',
          action: _isAdmin
              ? FilledButton.icon(
                  onPressed: () => _createOrEditLocation(),
                  icon: const Icon(Icons.add_business),
                  label: const LocalizedText('Añadir sucursal'),
                )
              : null,
        ),
        if (_isAdmin) ...[
          const SizedBox(height: 12),
          _organizationLocationValidationCard(),
          const SizedBox(height: 8),
          _organizationClockInPhotoCard(),
        ],
        const SizedBox(height: 14),
        if (_locations.isEmpty)
          const _EmptyState(
            icon: Icons.store_outlined,
            title: 'Todavía no hay sucursales',
            message: 'Un administrador debe crear la primera ubicación.',
          )
        else
          ..._locations.map(_locationCard),
      ],
    );
  }

  Widget _organizationLocationValidationCard() {
    final available = _locationValidationPolicy['available'] == true;
    final required = _locationValidationPolicy['organization_required'] == true;
    return Card(
      child: SwitchListTile(
        title: const LocalizedText('Exigir validación GPS en la organización'),
        subtitle: LocalizedText(
          available
              ? 'Se puede sobrescribir por sucursal o empleado.'
              : 'Esta función no está incluida en el plan actual.',
        ),
        value: available && required,
        onChanged: available ? _saveOrganizationLocationPolicy : null,
        secondary: const Icon(Icons.my_location_outlined),
      ),
    );
  }

  Widget _organizationClockInPhotoCard() {
    final available =
        _locationValidationPolicy['clock_in_photo_available'] == true;
    final required =
        _locationValidationPolicy['organization_clock_in_photo_required'] ==
        true;
    return Card(
      child: SwitchListTile(
        title: const LocalizedText('Require a photo at clock-in'),
        subtitle: LocalizedText(
          available
              ? 'Default for all locations; individual locations can override. Photos are kept for 30 days.'
              : 'Clock-in photo verification is not included in the current plan.',
        ),
        value: available && required,
        onChanged: available ? _saveOrganizationClockInPhotoPolicy : null,
        secondary: const Icon(Icons.camera_alt_outlined),
      ),
    );
  }

  Widget _locationCard(Map<String, dynamic> location) {
    final active = location['is_active'] == true;
    final locale = Localizations.localeOf(context);
    final jurisdiction = translateUiText(
      _jurisdictionLabel(location['jurisdiction'] as String? ?? 'ON'),
      locale,
    );
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppPalette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  color: AppPalette.tealDeep,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LocalizedText(
                    location['name'] as String? ?? '',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusPill(
                  label: active ? 'Activa' : 'Inactiva',
                  active: active,
                ),
                if (_isAdmin)
                  IconButton(
                    tooltip: translateUiText(
                      'Editar sucursal',
                      Localizations.localeOf(context),
                    ),
                    onPressed: () => _createOrEditLocation(location: location),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            LocalizedText(location['address'] as String? ?? ''),
            const SizedBox(height: 8),
            LocalizedText(
              '${translateUiText('Radio', locale)} '
              '${location['radius_meters']} m · '
              '${translateUiText('Precisión máx.', locale)} '
              '${location['max_accuracy_meters']} m · '
              '${location['timezone']} · $jurisdiction',
              style: const TextStyle(color: AppPalette.textMuted),
            ),
            if (_locationValidationPolicy['clock_in_photo_available'] ==
                true) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: AppPalette.textMuted,
                  ),
                  const SizedBox(width: 8),
                  LocalizedText(
                    switch (location['clock_in_photo_required']) {
                      true => 'Photo required at this location',
                      false => 'Photo disabled at this location',
                      _ => 'Photo setting inherited from organization',
                    },
                    style: const TextStyle(
                      color: AppPalette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _jurisdictionLabel(String code) => switch (code) {
    'ON' => 'Ontario',
    'QC' => 'Quebec',
    'BC' => 'British Columbia',
    'AB' => 'Alberta',
    'MB' => 'Manitoba',
    'SK' => 'Saskatchewan',
    'NS' => 'Nova Scotia',
    'NB' => 'New Brunswick',
    'PE' => 'Prince Edward Island',
    'NL' => 'Newfoundland and Labrador',
    'NT' => 'Northwest Territories',
    'NU' => 'Nunavut',
    'YT' => 'Yukon',
    'FE' => 'Federal',
    _ => code,
  };

  Widget _buildScheduleCalendarPage() {
    if (_locationValidationPolicy['schedule_calendar_available'] != true) {
      return const _EmptyState(
        icon: Icons.lock_outline,
        title: 'Calendario no disponible',
        message: 'El plan actual no incluye el calendario de horarios.',
      );
    }

    final firstOfMonth = DateTime(_calendarMonth.year, _calendarMonth.month);
    final gridStart = firstOfMonth.subtract(
      Duration(days: firstOfMonth.weekday - 1),
    );
    final eventsByDate = <String, List<Map<String, dynamic>>>{};
    for (final event in _calendarEvents) {
      final date = event['date'];
      if (date is String) {
        eventsByDate.putIfAbsent(date, () => []).add(event);
      }
    }
    final locale = Localizations.localeOf(context);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _buildSectionHeader(
          'Calendario de horarios',
          'Revisa turnos, días libres, cierres y asistencia real.',
          action: IconButton(
            tooltip: translateUiText('Actualizar', locale),
            onPressed: _isLoading ? null : _loadScheduleCalendar,
            icon: const Icon(Icons.refresh),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton(
              tooltip: translateUiText('Mes anterior', locale),
              onPressed: () => _moveCalendarMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatMonthYear(_calendarMonth),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            IconButton(
              tooltip: translateUiText('Mes siguiente', locale),
              onPressed: () => _moveCalendarMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 250,
          child: DropdownButtonFormField<int?>(
            initialValue: _calendarLocationFilter,
            decoration: InputDecoration(
              labelText: translateUiText('Todas las sucursales', locale),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              DropdownMenuItem<int?>(
                value: null,
                child: LocalizedText('Todas las sucursales'),
              ),
              ..._locations.map(
                (location) => DropdownMenuItem<int?>(
                  value: location['id'] as int,
                  child: LocalizedText(location['name'] as String),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _calendarLocationFilter = value);
              _loadScheduleCalendar();
            },
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          children: const [
            _CalendarLegend(color: AppPalette.tealDeep, label: 'Programado'),
            _CalendarLegend(color: Color(0xFF356CA5), label: 'Trabajado'),
            _CalendarLegend(color: Color(0xFFB36B00), label: 'Día libre'),
            _CalendarLegend(
              color: Color(0xFF8A4F9E),
              label: 'Cierre / festivo',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: const [
            Expanded(child: Center(child: LocalizedText('L'))),
            Expanded(child: Center(child: LocalizedText('M'))),
            Expanded(child: Center(child: LocalizedText('X'))),
            Expanded(child: Center(child: LocalizedText('J'))),
            Expanded(child: Center(child: LocalizedText('V'))),
            Expanded(child: Center(child: LocalizedText('S'))),
            Expanded(child: Center(child: LocalizedText('D'))),
          ],
        ),
        const SizedBox(height: 4),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
            childAspectRatio: 1.05,
          ),
          itemBuilder: (context, index) {
            final date = gridStart.add(Duration(days: index));
            final key = _calendarDateString(date);
            final events = eventsByDate[key] ?? const [];
            final inMonth = date.month == _calendarMonth.month;
            final scheduled = events
                .where(
                  (event) =>
                      event['type'] == 'scheduled' ||
                      event['type'] == 'special',
                )
                .length;
            final worked = events
                .where((event) => event['type'] == 'actual')
                .length;
            final daysOff = events
                .where((event) => event['type'] == 'day_off')
                .length;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _showScheduleDay(date, events),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: inMonth ? Colors.white : AppPalette.canvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        date.year == DateTime.now().year &&
                            date.month == DateTime.now().month &&
                            date.day == DateTime.now().day
                        ? AppPalette.tealDeep
                        : AppPalette.border,
                    width:
                        date.day == DateTime.now().day &&
                            date.month == DateTime.now().month &&
                            date.year == DateTime.now().year
                        ? 1.5
                        : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: inMonth
                            ? AppPalette.text
                            : const Color(0xFF9AA7A2),
                      ),
                    ),
                    const Spacer(),
                    if (scheduled > 0)
                      _CalendarCount(
                        count: scheduled,
                        color: AppPalette.tealDeep,
                      ),
                    if (worked > 0)
                      _CalendarCount(
                        count: worked,
                        color: const Color(0xFF356CA5),
                      ),
                    if (daysOff > 0)
                      _CalendarCount(
                        count: daysOff,
                        color: const Color(0xFFB36B00),
                      ),
                    if (events.any(
                      (event) =>
                          event['type'] == 'closure' ||
                          event['type'] == 'holiday',
                    ))
                      const Icon(
                        Icons.event_busy_outlined,
                        size: 13,
                        color: Color(0xFF8A4F9E),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        const LocalizedText(
          'Selecciona un día para consultar o modificar su programación.',
          style: TextStyle(color: AppPalette.textMuted),
        ),
      ],
    );
  }

  Future<void> _showScheduleDay(
    DateTime date,
    List<Map<String, dynamic>> events,
  ) async {
    final locale = Localizations.localeOf(context);
    final actualEvents = events
        .where((event) => event['type'] == 'actual')
        .toList();
    final plannedEvents = events
        .where(
          (event) => event['type'] == 'scheduled' || event['type'] == 'special',
        )
        .toList();
    final workedHours = actualEvents.fold<double>(
      0,
      (total, event) => total + ((event['hours'] as num?)?.toDouble() ?? 0),
    );
    final payableHoursComplete = actualEvents.every(
      (event) => event['payable_hours'] is num,
    );
    final payableHours = payableHoursComplete
        ? actualEvents.fold<double>(
            0,
            (total, event) =>
                total + (event['payable_hours'] as num).toDouble(),
          )
        : null;
    final grossEstimateComplete = actualEvents.every(
      (event) => event['gross_estimate_amount'] is num,
    );
    final grossEstimate = grossEstimateComplete
        ? actualEvents.fold<double>(
            0,
            (total, event) =>
                total + (event['gross_estimate_amount'] as num).toDouble(),
          )
        : null;
    final grossEstimateNeedsReview = actualEvents.any(
      (event) => event['gross_estimate_status'] == 'requires_review',
    );
    final plannedHours = plannedEvents.fold<double>(
      0,
      (total, event) => total + ((event['hours'] as num?)?.toDouble() ?? 0),
    );
    final workedEmployeeCount = actualEvents
        .map((event) => event['employee_id'])
        .whereType<int>()
        .toSet()
        .length;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(MaterialLocalizations.of(context).formatFullDate(date)),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (actualEvents.isNotEmpty || plannedEvents.isNotEmpty)
                  Card(
                    color: AppPalette.canvas,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          if (actualEvents.isNotEmpty &&
                              _isAdmin &&
                              _locationValidationPolicy['daily_gross_estimates_available'] ==
                                  true)
                            Text(
                              '${translateUiText('Personas que trabajaron', locale)}: $workedEmployeeCount · '
                              '${translateUiText('Horas transcurridas', locale)}: ${workedHours.toStringAsFixed(2)}'
                              '${payableHours == null ? '' : ' · ${translateUiText('Horas pagables', locale)}: ${payableHours.toStringAsFixed(2)}'}',
                            ),
                          if (actualEvents.isNotEmpty)
                            Text(
                              grossEstimate == null
                                  ? '${translateUiText('Gross estimate', locale)}: ${translateUiText('Needs review', locale)}'
                                  : '${translateUiText('Gross estimate', locale)}${grossEstimateNeedsReview ? ' · ${translateUiText('Needs review', locale)}' : ''}: \$${grossEstimate.toStringAsFixed(2)} CAD',
                            ),
                          if (plannedEvents.isNotEmpty)
                            Text(
                              '${translateUiText('Horas programadas', locale)}: ${plannedHours.toStringAsFixed(2)}',
                            ),
                        ],
                      ),
                    ),
                  ),
                if (events.isEmpty)
                  const _EmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'Sin eventos',
                    message:
                        'No hay horarios ni fichajes registrados para esta fecha.',
                  )
                else
                  for (final event in events) _calendarEventTile(event, locale),
                const Divider(height: 24),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pop(context, {'action': 'shift'}),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const LocalizedText('Asignar turno'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pop(context, {'action': 'day_off'}),
                      icon: const Icon(Icons.event_busy_outlined),
                      label: const LocalizedText('Asignar día libre'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pop(context, {'action': 'closure'}),
                      icon: const Icon(Icons.store_mall_directory_outlined),
                      label: const LocalizedText('Cerrar empresa o sucursal'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: LocalizedText(translateUiText('Cerrar', locale)),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    final action = result['action'];
    if (action == 'shift' || action == 'day_off' || action == 'closure') {
      await _openCalendarAction(action as String, date);
      return;
    }
    final id = result['id'] as int?;
    if (id == null) return;
    try {
      switch (action) {
        case 'cancel_day_off':
          await widget.api.cancelCalendarDayOff(id);
          break;
        case 'cancel_closure':
          await widget.api.cancelScheduleClosure(id);
          break;
        case 'cancel_special':
          await widget.api.cancelEmployeeSpecialShift(
            result['employee_id'] as int,
            id,
          );
          break;
      }
      _showMessage('Calendario actualizado.');
      await _loadScheduleCalendar();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Widget _calendarEventTile(Map<String, dynamic> event, Locale locale) {
    final type = event['type'] as String? ?? '';
    final eventName = switch (type) {
      'scheduled' => 'Programado',
      'special' => 'Turno especial',
      'actual' => 'Trabajado',
      'day_off' => 'Día libre',
      'closure' => 'Cierre',
      'holiday' => 'Festivo',
      'leave' => 'Ausencia',
      _ => type,
    };
    final name =
        event['employee_name'] as String? ??
        event['name'] as String? ??
        event['location_name'] as String? ??
        (event['location_id'] == null
            ? translateUiText('Todas las sucursales', locale)
            : '');
    final start = event['start_time'] as String?;
    final end = event['end_time'] as String?;
    final hours = (event['hours'] as num?)?.toDouble();
    final payableHours = (event['payable_hours'] as num?)?.toDouble();
    final grossEstimate = (event['gross_estimate_amount'] as num?)?.toDouble();
    final effectiveHourlyRate = (event['effective_hourly_rate'] as num?)
        ?.toDouble();
    final unpaidBreakMinutes =
        (event['unpaid_break_minutes'] as num?)?.toDouble() ?? 0;
    final unclassifiedBreakCount =
        (event['unclassified_break_count'] as num?)?.toInt() ?? 0;
    final breaks = (event['breaks'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final subtitle = <String>[
      if (event['location_name'] is String) event['location_name'] as String,
      if (start != null) '$start${end == null ? '' : '–$end'}',
      if (hours != null)
        type == 'actual'
            ? '${translateUiText('Horas transcurridas', locale)}: ${hours.toStringAsFixed(2)} h'
            : '${hours.toStringAsFixed(2)} h',
      if (payableHours != null)
        '${translateUiText('Horas pagables', locale)} ${payableHours.toStringAsFixed(2)}',
      if (effectiveHourlyRate != null)
        '${translateUiText('Gross rate', locale)}: \$${effectiveHourlyRate.toStringAsFixed(2)} CAD/h',
      if (grossEstimate != null)
        '${translateUiText('Gross estimate', locale)}: \$${grossEstimate.toStringAsFixed(2)} CAD',
      if (event['gross_estimate_status'] == 'requires_review')
        translateUiText('Needs review', locale),
      if (event['gross_estimate_reason'] is String)
        translateUiText(event['gross_estimate_reason'] as String, locale),
      if (event['gross_estimate_note'] is String)
        translateUiText(event['gross_estimate_note'] as String, locale),
      if (unpaidBreakMinutes > 0)
        '${translateUiText('Unpaid breaks', locale)}: ${unpaidBreakMinutes.toStringAsFixed(0)} min',
      if (unclassifiedBreakCount > 0)
        '${translateUiText('Unclassified breaks', locale)}: $unclassifiedBreakCount',
      if (breaks.isNotEmpty)
        '${breaks.length} ${translateUiText('Breaks', locale)}',
      if (event['break_tracking_complete'] == false)
        translateUiText('Break records incomplete', locale),
      if (event['reason'] is String) event['reason'] as String,
      if (event['status'] == 'in_progress') 'En curso',
    ].join(' · ');
    final removable =
        type == 'day_off' || type == 'closure' || type == 'special';
    final action = switch (type) {
      'day_off' => 'cancel_day_off',
      'closure' => 'cancel_closure',
      'special' => 'cancel_special',
      _ => null,
    };
    return ListTile(
      dense: true,
      leading: Icon(switch (type) {
        'actual' => Icons.access_time,
        'day_off' => Icons.event_busy_outlined,
        'closure' || 'holiday' => Icons.event,
        'leave' => Icons.beach_access_outlined,
        _ => Icons.schedule,
      }),
      title: Text(
        '$name · ${translateUiText(eventName, locale)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: removable && action != null
          ? IconButton(
              tooltip: translateUiText('Quitar excepción', locale),
              onPressed: () => Navigator.pop(context, {
                'action': action,
                'id': event['id'],
                'employee_id': event['employee_id'],
              }),
              icon: const Icon(Icons.undo_outlined),
            )
          : type == 'actual'
          ? IconButton(
              tooltip: translateUiText('Review breaks', locale),
              onPressed: () => _reviewShiftBreaks(event),
              icon: const Icon(Icons.free_breakfast_outlined),
            )
          : null,
    );
  }

  Future<void> _reviewShiftBreaks(Map<String, dynamic> event) async {
    final shiftId = event['id'] as int;
    Map<String, dynamic> review;
    try {
      review = await widget.api.shiftBreaks(shiftId);
    } on AdminApiException catch (error) {
      _showMessage(error.message);
      return;
    }
    if (!mounted) return;
    final breaks = (review['breaks'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _ShiftBreakReviewDialog(
        employeeName: event['employee_name'] as String? ?? '',
        locationName: event['location_name'] as String? ?? '',
        breaks: breaks,
        trackingComplete: review['break_tracking_complete'] == true,
        shiftOpen: event['status'] == 'in_progress',
        canModify: _isAdmin,
        locale: widget.locale,
      ),
    );
    if (result == null || !mounted) return;
    try {
      final action = result['action'];
      if (action == 'tracking') {
        await widget.api.updateShiftBreakTracking(
          shiftId: shiftId,
          complete: result['complete'] as bool,
          reason: result['reason'] as String,
        );
      } else if (action == 'add' || action == 'edit') {
        final draft = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (context) => _ShiftBreakEditDialog(
            locale: widget.locale,
            timezone: event['timezone'] as String? ?? 'UTC',
            date: event['date'] as String,
            breakData: result['break'] as Map<String, dynamic>?,
          ),
        );
        if (draft == null) return;
        if (action == 'add') {
          await widget.api.createShiftBreak(
            shiftId: shiftId,
            startedAt: draft['started_at'] as String,
            endedAt: draft['ended_at'] as String,
            paymentClassification: draft['payment_classification'] as String,
            reason: draft['reason'] as String,
          );
        } else {
          await widget.api.updateShiftBreak(
            shiftId: shiftId,
            breakId: (result['break'] as Map<String, dynamic>)['id'] as int,
            startedAt: draft['started_at'] as String,
            endedAt: draft['ended_at'] as String,
            paymentClassification: draft['payment_classification'] as String,
            reason: draft['reason'] as String,
          );
        }
      }
      _showMessage('Calendario actualizado.');
      await _loadScheduleCalendar();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _openCalendarAction(String action, DateTime date) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _CalendarActionDialog(
        action: action,
        date: date,
        employees: _employees
            .where((employee) => employee['is_active'] == true)
            .toList(),
        locations: _activeLocations,
        isAdmin: _isAdmin,
        locale: widget.locale,
      ),
    );
    if (result == null) return;
    try {
      switch (action) {
        case 'shift':
          final count = await widget.api.createCalendarSpecialShifts(
            employeeIds: result['employee_ids'] as List<int>,
            shift: result,
          );
          if (count > 0) _showMessage('Calendario actualizado.');
          break;
        case 'day_off':
          final count = await widget.api.createCalendarDayOffs(
            employeeIds: result['employee_ids'] as List<int>,
            shiftDate: result['shift_date'] as String,
            reason: result['reason'] as String,
            locationId: result['location_id'] as int?,
          );
          if (count > 0) _showMessage('Calendario actualizado.');
          break;
        case 'closure':
          await widget.api.createScheduleClosure(
            startDate: result['start_date'] as String,
            endDate: result['end_date'] as String,
            reason: result['reason'] as String,
            locationId: result['location_id'] as int?,
          );
          _showMessage('Calendario actualizado.');
          break;
      }
      await _loadScheduleCalendar();
    } on AdminApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Widget _buildShiftsPage() {
    final shiftsByEmployee = <String, List<Map<String, dynamic>>>{};
    for (final shift in _shifts) {
      final employeeName = shift['employee_name'] as String? ?? '';
      final employeeId = shift['employee_id'];
      final key = employeeId == null ? 'name:$employeeName' : 'id:$employeeId';
      shiftsByEmployee.putIfAbsent(key, () => []).add(shift);
    }
    final openShifts = _shifts
        .where((shift) => shift['clocked_out_at_utc'] == null)
        .length;
    final elapsedHours = _shifts.fold<double>(
      0,
      (total, shift) =>
          total + ((shift['hours_worked'] as num?)?.toDouble() ?? 0),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _buildSectionHeader(
          'Registro de turnos',
          'Las horas se muestran en la zona horaria de cada sucursal.',
          action: OutlinedButton.icon(
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh),
            label: const LocalizedText('Actualizar'),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: const Border.fromBorderSide(
              BorderSide(color: AppPalette.border),
            ),
          ),
          child: Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              _shiftOverviewStat('Turnos recientes', '${_shifts.length}'),
              _shiftOverviewStat('Abiertos', '$openShifts'),
              _shiftOverviewStat('Cerrados', '${_shifts.length - openShifts}'),
              _shiftOverviewStat(
                'Horas transcurridas',
                '${elapsedHours.toStringAsFixed(2)} h',
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 3),
          child: LocalizedText(
            'Mostrando hasta los 100 turnos más recientes según los filtros.',
            style: TextStyle(color: AppPalette.textMuted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 230,
              child: DropdownButtonFormField<int?>(
                initialValue: _shiftLocationFilter,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Todas las sucursales',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: LocalizedText('Todas las sucursales'),
                  ),
                  ..._locations.map(
                    (location) => DropdownMenuItem<int?>(
                      value: location['id'] as int,
                      child: LocalizedText(location['name'] as String),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() => _shiftLocationFilter = value);
                  _refresh();
                },
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                initialValue: _shiftStatus,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Estado',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: LocalizedText('Todos')),
                  DropdownMenuItem(
                    value: 'open',
                    child: LocalizedText('Abiertos'),
                  ),
                  DropdownMenuItem(
                    value: 'closed',
                    child: LocalizedText('Cerrados'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _shiftStatus = value);
                  _refresh();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_shifts.isEmpty)
          const _EmptyState(
            icon: Icons.schedule_outlined,
            title: 'No hay turnos para mostrar',
            message: 'Prueba otro filtro o actualiza la lista.',
          )
        else
          ...shiftsByEmployee.entries.map(
            (entry) => _employeeShiftsCard(entry.key, entry.value),
          ),
      ],
    );
  }

  Widget _shiftOverviewStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppPalette.text,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        LocalizedText(
          label,
          style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _employeeShiftsCard(
    String employeeKey,
    List<Map<String, dynamic>> shifts,
  ) {
    final elapsedHours = shifts.fold<double>(
      0,
      (total, shift) =>
          total + ((shift['hours_worked'] as num?)?.toDouble() ?? 0),
    );
    final shiftsLabel = translateUiText(
      shifts.length == 1 ? 'Turno' : 'Turnos',
      widget.locale,
    );
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppPalette.border),
      ),
      child: ExpansionTile(
        key: PageStorageKey<String>(employeeKey),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        visualDensity: VisualDensity.compact,
        title: Text(
          shifts.first['employee_name'] as String? ?? '',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${shifts.length} $shiftsLabel · '
          '${elapsedHours.toStringAsFixed(2)} '
          '${translateUiText('hours worked', widget.locale)}',
          style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
        ),
        children: [
          for (var index = 0; index < shifts.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 12, endIndent: 12),
            _shiftRow(shifts[index]),
          ],
        ],
      ),
    );
  }

  Widget _shiftRow(Map<String, dynamic> shift) {
    return _AdminShiftSummaryTile(
      key: ValueKey<int>(shift['id'] as int),
      api: widget.api,
      shift: shift,
      locale: widget.locale,
      revision: _shiftDataRevision,
      canLoadSummary: true,
      canViewPay:
          _isAdmin &&
          _locationValidationPolicy['daily_gross_estimates_available'] == true,
      onAdjust: () => _adjustShift(shift),
      onShowHistory: () => _showAdjustments(shift),
      onReviewBreaks: () async {
        await _reviewShiftBreaks({
          ...shift,
          'date': (shift['clocked_in_at_local'] as String? ?? '')
              .split(' ')
              .first,
          'status': shift['clocked_out_at_utc'] == null
              ? 'in_progress'
              : 'worked',
        });
        await _refresh();
      },
    );
  }

  Widget _buildLeaveRequestsPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      children: [
        _buildSectionHeader(
          'Solicitudes de ausencia',
          'Revisa vacaciones y otras ausencias de tus sucursales asignadas.',
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String>(
            initialValue: _leaveStatus,
            decoration: InputDecoration(
              labelText: translateUiText(
                'Estado de solicitud',
                Localizations.localeOf(context),
              ),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(
                value: 'pending',
                child: LocalizedText('Pendientes'),
              ),
              DropdownMenuItem(
                value: 'approved',
                child: LocalizedText('Aprobadas'),
              ),
              DropdownMenuItem(
                value: 'rejected',
                child: LocalizedText('Rechazadas'),
              ),
              DropdownMenuItem(value: 'all', child: LocalizedText('Todas')),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _leaveStatus = value);
              _refresh();
            },
          ),
        ),
        const SizedBox(height: 14),
        if (_leaveRequests.isEmpty)
          const _EmptyState(
            icon: Icons.event_available_outlined,
            title: 'No hay solicitudes en esta vista',
            message: 'Actualiza la lista o cambia el filtro de estado.',
          )
        else
          ..._leaveRequests.map(_leaveRequestAdminCard),
      ],
    );
  }

  Widget _leaveRequestAdminCard(Map<String, dynamic> request) {
    final pending = request['status'] == 'pending';
    final startDate = request['start_date'] as String? ?? '';
    final endDate = request['end_date'] as String? ?? '';
    final startTime = request['start_time'] as String?;
    final endTime = request['end_time'] as String?;
    final dateRange = startDate == endDate
        ? startDate
        : '$startDate — $endDate';
    final hours = startTime == null || endTime == null
        ? 'Día completo'
        : '${startTime.substring(0, 5)} — ${endTime.substring(0, 5)}';
    final status = request['status'] as String? ?? 'pending';
    final statusLabel = switch (status) {
      'approved' => 'Aprobada',
      'rejected' => 'Rechazada',
      'withdrawn' => 'Retirada',
      _ => 'Pendiente',
    };
    final leaveLabel = switch (request['leave_type']) {
      'vacation' => 'Vacaciones',
      'sick' => 'Enfermedad',
      _ => 'Otra ausencia',
    };
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppPalette.border),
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
                    request['employee_name'] as String? ?? '',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusPill(
                  label: statusLabel,
                  active: pending || status == 'approved',
                ),
              ],
            ),
            const SizedBox(height: 5),
            LocalizedText(
              '$leaveLabel · ${request['location_name']}',
              style: const TextStyle(color: AppPalette.textMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 10,
              children: [
                _ShiftTime(label: 'Fechas', value: dateRange),
                _ShiftTime(label: 'Horario', value: hours),
                _ShiftTime(
                  label: 'Zona horaria',
                  value: request['timezone'] as String? ?? 'America/Toronto',
                ),
              ],
            ),
            if ((request['reason'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              LocalizedText(
                'Nota: ${request['reason']}',
                style: const TextStyle(color: AppPalette.textMuted),
              ),
            ],
            if ((request['decision_note'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              LocalizedText(
                'Respuesta: ${request['decision_note']}',
                style: const TextStyle(color: AppPalette.textMuted),
              ),
            ],
            if (pending) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _reviewLeaveRequest(request, 'approved'),
                    icon: const Icon(Icons.check),
                    label: const LocalizedText('Aprobar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _reviewLeaveRequest(request, 'rejected'),
                    icon: const Icon(Icons.close),
                    label: const LocalizedText('Rechazar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle, {Widget? action}) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      spacing: 12,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LocalizedText(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              LocalizedText(
                subtitle,
                style: const TextStyle(color: AppPalette.textMuted),
              ),
            ],
          ),
        ),
        ?action,
      ],
    );
  }

  String _formatUtc(dynamic value) {
    if (value is! String) return '—';
    final date = DateTime.tryParse('${value.replaceFirst(' ', 'T')}Z');
    if (date == null) return value;
    return '${date.toLocal()}';
  }
}

class _AdminBrand extends StatelessWidget {
  const _AdminBrand();

  @override
  Widget build(BuildContext context) {
    return AppLogo(variant: AppLogoVariant.lockupNavy, height: 94);
  }
}

class _ApiConfigurationMessage extends StatelessWidget {
  const _ApiConfigurationMessage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: LocalizedText(
            'La dirección del API no está configurada. Define API_BASE_URL para iniciar el panel.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.message,
    this.isError = false,
    this.isWarning = false,
  });

  final String message;
  final bool isError;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final foreground = isError
        ? AppPalette.error
        : isWarning
        ? AppPalette.warning
        : AppPalette.tealDeep;
    final background = isError
        ? AppPalette.errorSoft
        : isWarning
        ? AppPalette.warningSoft
        : AppPalette.infoSoft;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LocalizedText(message, style: TextStyle(color: foreground)),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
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
      width: 220,
      child: Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppPalette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: AppPalette.tealDeep),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(
                      value,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    LocalizedText(
                      label,
                      style: const TextStyle(color: AppPalette.textMuted),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: AppPalette.tealDeep),
          const SizedBox(height: 12),
          LocalizedText(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppPalette.textMuted),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppPalette.tealDeep : AppPalette.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
      ),
      child: LocalizedText(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ShiftTime extends StatelessWidget {
  const _ShiftTime({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocalizedText(
          label,
          style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
        ),
        LocalizedText(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _NewEmployee {
  const _NewEmployee(this.name, this.locationIds);

  final String name;
  final List<int> locationIds;
}

class _EmployeePortalAccountDialog extends StatefulWidget {
  const _EmployeePortalAccountDialog({required this.employeeName});

  final String employeeName;

  @override
  State<_EmployeePortalAccountDialog> createState() =>
      _EmployeePortalAccountDialogState();
}

class _EmployeePortalAccountDialogState
    extends State<_EmployeePortalAccountDialog> {
  final _email = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Ingresa un correo electrónico válido.');
      return;
    }
    Navigator.pop(context, email);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Crear acceso al portal'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalizedText(
              'Se configurará una cuenta personal para ${widget.employeeName}.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: translateUiText(
                  'Correo del empleado',
                  Localizations.localeOf(context),
                ),
                prefixIcon: Icon(Icons.email_outlined),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 10),
            const LocalizedText(
              'Se generará una contraseña temporal de un solo uso. El empleado tendrá que cambiarla al entrar.',
              style: TextStyle(color: AppPalette.textMuted),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              LocalizedText(
                _error!,
                style: const TextStyle(color: AppPalette.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const LocalizedText('Crear acceso'),
        ),
      ],
    );
  }
}

class _LeaveDecisionDialog extends StatefulWidget {
  const _LeaveDecisionDialog({required this.decision});

  final String decision;

  @override
  State<_LeaveDecisionDialog> createState() => _LeaveDecisionDialogState();
}

class _LeaveDecisionDialogState extends State<_LeaveDecisionDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approved = widget.decision == 'approved';
    return AlertDialog(
      title: LocalizedText(
        approved ? 'Aprobar solicitud' : 'Rechazar solicitud',
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalizedText(
              approved
                  ? 'Confirma que deseas aprobar esta ausencia.'
                  : 'Confirma que deseas rechazar esta ausencia.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: translateUiText(
                  'Nota para el empleado (opcional)',
                  Localizations.localeOf(context),
                ),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          child: LocalizedText(approved ? 'Aprobar' : 'Rechazar'),
        ),
      ],
    );
  }
}

class _EmployeeEmploymentEditor extends StatefulWidget {
  const _EmployeeEmploymentEditor({
    required this.employment,
    required this.locations,
  });

  final Map<String, dynamic> employment;
  final List<Map<String, dynamic>> locations;

  @override
  State<_EmployeeEmploymentEditor> createState() =>
      _EmployeeEmploymentEditorState();
}

class _EmployeeEmploymentEditorState extends State<_EmployeeEmploymentEditor> {
  static const _weekdayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  late final TextEditingController _name;
  late final TextEditingController _portalEmail;
  late final TextEditingController _hiredOn;
  late final TextEditingController _effectiveFrom;
  late final TextEditingController _grossAmount;
  late final TextEditingController _weeklyHours;
  late final TextEditingController _vacationPercent;
  late final TextEditingController _agreementNote;
  late final bool _hasPortalAccount;
  late final Set<int> _selectedLocationIds;
  late final Set<int> _enabledWeekdays;
  late final Map<int, TextEditingController> _startTimes;
  late final Map<int, TextEditingController> _endTimes;
  late final Map<int, TextEditingController> _breaks;
  late final Map<int, int> _weekdayLocations;
  late String _compensationType;
  late String _holidayOption;
  late bool _holidayOptionAgreed;
  String? _error;

  Map<String, dynamic> get _employee =>
      Map<String, dynamic>.from(widget.employment['employee'] as Map);
  Map<String, dynamic>? get _compensation {
    final value = widget.employment['compensation'];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  @override
  void initState() {
    super.initState();
    final employee = _employee;
    final compensation = _compensation;
    final versions =
        (widget.employment['schedule_versions'] as List? ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
    final today = _dateString(DateTime.now());
    final currentSchedule = versions.cast<Map<String, dynamic>?>().firstWhere(
      (version) =>
          version != null &&
          (version['effective_from'] as String).compareTo(today) <= 0 &&
          (version['effective_to'] == null ||
              (version['effective_to'] as String).compareTo(today) >= 0),
      orElse: () => versions.isEmpty ? null : versions.first,
    );
    final scheduleDays = (currentSchedule?['days'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();

    _name = TextEditingController(text: employee['full_name'] as String? ?? '');
    _hasPortalAccount =
        (employee['portal_email'] as String?)?.isNotEmpty == true;
    _portalEmail = TextEditingController(
      text: employee['portal_email'] as String? ?? '',
    );
    _hiredOn = TextEditingController(
      text: employee['hired_on'] as String? ?? '',
    );
    _effectiveFrom = TextEditingController(text: today);
    _compensationType =
        compensation?['compensation_type'] as String? ?? 'hourly';
    _grossAmount = TextEditingController(
      text: compensation?['gross_amount']?.toString() ?? '',
    );
    _weeklyHours = TextEditingController(
      text: compensation?['standard_weekly_hours']?.toString() ?? '40',
    );
    _vacationPercent = TextEditingController(
      text: compensation?['vacation_pay_percent']?.toString() ?? '4',
    );
    _holidayOption =
        compensation?['holiday_work_option'] as String? ?? 'legal_default';
    _holidayOptionAgreed =
        compensation?['holiday_option_agreed'] as bool? ?? false;
    _agreementNote = TextEditingController(
      text: compensation?['agreement_note'] as String? ?? '',
    );
    _selectedLocationIds = (employee['locations'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => item['id'])
        .whereType<int>()
        .toSet();
    if (_selectedLocationIds.isEmpty && widget.locations.isNotEmpty) {
      _selectedLocationIds.add(widget.locations.first['id'] as int);
    }

    _enabledWeekdays = {};
    _startTimes = {};
    _endTimes = {};
    _breaks = {};
    _weekdayLocations = {};
    for (var weekday = 1; weekday <= 7; weekday++) {
      final day = scheduleDays.cast<Map<String, dynamic>?>().firstWhere(
        (item) => item?['weekday'] == weekday,
        orElse: () => null,
      );
      if (day != null) {
        _enabledWeekdays.add(weekday);
        _startTimes[weekday] = TextEditingController(
          text: day['start_time'] as String? ?? '09:00',
        );
        _endTimes[weekday] = TextEditingController(
          text: day['end_time'] as String? ?? '17:00',
        );
        _breaks[weekday] = TextEditingController(
          text: day['unpaid_break_minutes']?.toString() ?? '60',
        );
        _weekdayLocations[weekday] =
            day['location_id'] as int? ??
            (_selectedLocationIds.isEmpty ? 0 : _selectedLocationIds.first);
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _portalEmail.dispose();
    _hiredOn.dispose();
    _effectiveFrom.dispose();
    _grossAmount.dispose();
    _weeklyHours.dispose();
    _vacationPercent.dispose();
    _agreementNote.dispose();
    for (final controller in _startTimes.values) {
      controller.dispose();
    }
    for (final controller in _endTimes.values) {
      controller.dispose();
    }
    for (final controller in _breaks.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  double _scheduledHours() {
    var total = 0.0;
    for (final weekday in _enabledWeekdays) {
      final start = _parseMinutes(_startTimes[weekday]!.text);
      final end = _parseMinutes(_endTimes[weekday]!.text);
      final breakMinutes = int.tryParse(_breaks[weekday]!.text) ?? 0;
      if (start == null || end == null || end <= start) continue;
      total += ((end - start) - breakMinutes) / 60;
    }
    return total;
  }

  int? _parseMinutes(String value) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(value.trim());
    if (match == null) return null;
    return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  void _toggleWeekday(int weekday, bool enabled) {
    setState(() {
      if (enabled) {
        _enabledWeekdays.add(weekday);
        _startTimes[weekday] ??= TextEditingController(text: '09:00');
        _endTimes[weekday] ??= TextEditingController(text: '17:00');
        _breaks[weekday] ??= TextEditingController(text: '60');
        _weekdayLocations[weekday] ??= _selectedLocationIds.isEmpty
            ? 0
            : _selectedLocationIds.first;
      } else {
        _enabledWeekdays.remove(weekday);
      }
      if (_enabledWeekdays.isNotEmpty) {
        _weeklyHours.text = _scheduledHours().toStringAsFixed(2);
      }
    });
  }

  void _save() {
    final name = _name.text.trim();
    final hire = _hiredOn.text.trim();
    final effective = _effectiveFrom.text.trim();
    final amount = double.tryParse(_grossAmount.text.trim());
    final hours = double.tryParse(_weeklyHours.text.trim());
    final vacation = double.tryParse(_vacationPercent.text.trim());
    if (name.isEmpty || hire.isEmpty || effective.isEmpty) {
      setState(
        () => _error = 'Completa el nombre, fecha de contratación y vigencia.',
      );
      return;
    }
    if (!_hasPortalAccount && _portalEmail.text.trim().isNotEmpty) {
      setState(
        () => _error =
            'Crea primero el acceso del portal desde el menú del empleado.',
      );
      return;
    }
    final isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (!isoDate.hasMatch(hire) || !isoDate.hasMatch(effective)) {
      setState(() => _error = 'Usa fechas válidas con formato YYYY-MM-DD.');
      return;
    }
    if (_selectedLocationIds.isEmpty) {
      setState(() => _error = 'Asigna al empleado a una o más sucursales.');
      return;
    }
    if (amount == null ||
        amount <= 0 ||
        hours == null ||
        hours <= 0 ||
        vacation == null ||
        vacation < 0 ||
        vacation > 20) {
      setState(
        () => _error =
            'Revisa el importe, horas semanales y porcentaje de vacaciones.',
      );
      return;
    }
    final scheduleDays = <Map<String, dynamic>>[];
    for (final weekday in _enabledWeekdays) {
      final start = _startTimes[weekday]!.text.trim();
      final end = _endTimes[weekday]!.text.trim();
      final breakMinutes = int.tryParse(_breaks[weekday]!.text.trim());
      final locationId = _weekdayLocations[weekday];
      if (_parseMinutes(start) == null ||
          _parseMinutes(end) == null ||
          _parseMinutes(end)! <= _parseMinutes(start)! ||
          breakMinutes == null ||
          breakMinutes < 0 ||
          locationId == null ||
          !_selectedLocationIds.contains(locationId)) {
        setState(
          () => _error = 'Revisa las horas, descanso y sucursal de cada día.',
        );
        return;
      }
      scheduleDays.add({
        'weekday': weekday,
        'location_id': locationId,
        'start_time': start,
        'end_time': end,
        'unpaid_break_minutes': breakMinutes,
      });
    }
    if (scheduleDays.isNotEmpty && (_scheduledHours() - hours).abs() > 0.05) {
      setState(
        () => _error =
            'Las horas semanales deben coincidir con el horario: ${_scheduledHours().toStringAsFixed(2)} h.',
      );
      return;
    }
    if (_holidayOption == 'cash_premium' && !_holidayOptionAgreed) {
      setState(
        () => _error =
            'Confirma que existe un acuerdo escrito/electrónico para pagar la prima en efectivo.',
      );
      return;
    }

    Navigator.pop(context, {
      'full_name': name,
      'hired_on': hire,
      'portal_email': _portalEmail.text.trim(),
      'effective_from': effective,
      'location_ids': _selectedLocationIds.toList(),
      'compensation_type': _compensationType,
      'gross_amount': amount,
      'standard_weekly_hours': hours,
      'vacation_pay_percent': vacation,
      'holiday_work_option': _holidayOption,
      'holiday_option_agreed': _holidayOptionAgreed,
      'agreement_note': _agreementNote.text.trim(),
      'schedule_days': scheduleDays,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText('Empleado · ${_employee['full_name']}'),
      content: SizedBox(
        width: 820,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LocalizedText(
                'Perfil',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Nombre completo',
                    Localizations.localeOf(context),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _portalEmail,
                keyboardType: TextInputType.emailAddress,
                enabled: _hasPortalAccount,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Correo del portal del empleado',
                    Localizations.localeOf(context),
                  ),
                  helperText:
                      'Crea o restablece el acceso desde las acciones del empleado.',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 220,
                    child: _DatePickerField(
                      controller: _hiredOn,
                      label: 'Fecha contratación (YYYY-MM-DD)',
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: _DatePickerField(
                      controller: _effectiveFrom,
                      label: 'Vigente desde (YYYY-MM-DD)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const LocalizedText(
                'Sucursales asignadas',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 10,
                children: widget.locations.map((location) {
                  final id = location['id'] as int;
                  return FilterChip(
                    label: LocalizedText(location['name'] as String),
                    selected: _selectedLocationIds.contains(id),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedLocationIds.add(id);
                        } else {
                          _selectedLocationIds.remove(id);
                          if (_selectedLocationIds.isNotEmpty) {
                            for (final weekday in _enabledWeekdays) {
                              if (_weekdayLocations[weekday] == id) {
                                _weekdayLocations[weekday] =
                                    _selectedLocationIds.first;
                              }
                            }
                          }
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              const LocalizedText(
                'Compensación bruta (CAD)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      initialValue: _compensationType,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Modalidad',
                          Localizations.localeOf(context),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'hourly',
                          child: LocalizedText('Por hora'),
                        ),
                        DropdownMenuItem(
                          value: 'annual_salary',
                          child: LocalizedText('Salario anual'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _compensationType = value);
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: TextField(
                      controller: _grossAmount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: _compensationType == 'hourly'
                            ? translateUiText(
                                'Tarifa bruta / hora',
                                Localizations.localeOf(context),
                              )
                            : translateUiText(
                                'Salario bruto / año',
                                Localizations.localeOf(context),
                              ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _weeklyHours,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Horas semanales',
                          Localizations.localeOf(context),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _vacationPercent,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Vacaciones (%)',
                          Localizations.localeOf(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              LocalizedText(
                'Horas en el horario: ${_scheduledHours().toStringAsFixed(2)} h/semana. '
                'El monto es bruto; aún no se estiman impuestos ni neto.',
                style: const TextStyle(
                  color: AppPalette.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _holidayOption,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Pago si trabaja en feriado',
                    Localizations.localeOf(context),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'legal_default',
                    child: LocalizedText('Usar opción legal predeterminada'),
                  ),
                  DropdownMenuItem(
                    value: 'cash_premium',
                    child: LocalizedText('Prima en efectivo'),
                  ),
                  DropdownMenuItem(
                    value: 'substitute_day',
                    child: LocalizedText('Día sustituto pagado'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _holidayOption = value);
                },
              ),
              if (_holidayOption != 'legal_default')
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _holidayOptionAgreed,
                  title: const LocalizedText(
                    'Existe el acuerdo escrito/electrónico requerido cuando aplica',
                  ),
                  onChanged: (value) =>
                      setState(() => _holidayOptionAgreed = value ?? false),
                ),
              if (_holidayOption != 'legal_default')
                TextField(
                  controller: _agreementNote,
                  decoration: InputDecoration(
                    labelText: translateUiText(
                      'Referencia/nota del acuerdo (opcional)',
                      Localizations.localeOf(context),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: LocalizedText(
                      'Horario semanal recurrente',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      for (var weekday = 1; weekday <= 5; weekday++) {
                        _toggleWeekday(weekday, true);
                        _startTimes[weekday]!.text = '09:00';
                        _endTimes[weekday]!.text = '17:00';
                        _breaks[weekday]!.text = '60';
                        if (_selectedLocationIds.isNotEmpty) {
                          _weekdayLocations[weekday] =
                              _selectedLocationIds.first;
                        }
                      }
                      _weeklyHours.text = '35';
                      setState(() {});
                    },
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const LocalizedText('Lun–Vie 9–5'),
                  ),
                ],
              ),
              const LocalizedText(
                'El descanso no pagado se resta de las horas. Los turnos especiales se programan desde el menú del empleado.',
                style: TextStyle(color: AppPalette.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              ...List.generate(7, (index) {
                final weekday = index + 1;
                final enabled = _enabledWeekdays.contains(weekday);
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 6),
                  color: AppPalette.canvas,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        SizedBox(
                          width: 116,
                          child: CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: enabled,
                            title: LocalizedText(_weekdayNames[index]),
                            onChanged: (value) =>
                                _toggleWeekday(weekday, value ?? false),
                          ),
                        ),
                        if (enabled) ...[
                          SizedBox(
                            width: 120,
                            child: DropdownButtonFormField<int>(
                              initialValue:
                                  widget.locations.any(
                                    (location) =>
                                        location['id'] ==
                                        _weekdayLocations[weekday],
                                  )
                                  ? _weekdayLocations[weekday]
                                  : (widget.locations.isEmpty
                                        ? null
                                        : widget.locations.first['id'] as int),
                              decoration: InputDecoration(
                                labelText: translateUiText(
                                  'Sucursal',
                                  Localizations.localeOf(context),
                                ),
                                isDense: true,
                              ),
                              items: widget.locations
                                  .where(
                                    (location) => _selectedLocationIds.contains(
                                      location['id'],
                                    ),
                                  )
                                  .map(
                                    (location) => DropdownMenuItem<int>(
                                      value: location['id'] as int,
                                      child: LocalizedText(
                                        location['name'] as String,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(
                                  () => _weekdayLocations[weekday] = value,
                                );
                              },
                            ),
                          ),
                          SizedBox(
                            width: 84,
                            child: TextField(
                              controller: _startTimes[weekday],
                              keyboardType: TextInputType.datetime,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(5),
                              ],
                              decoration: InputDecoration(
                                labelText: translateUiText(
                                  'Inicio',
                                  Localizations.localeOf(context),
                                ),
                                hintText: translateUiText(
                                  '09:00',
                                  Localizations.localeOf(context),
                                ),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {
                                _weeklyHours.text = _scheduledHours()
                                    .toStringAsFixed(2);
                              }),
                            ),
                          ),
                          SizedBox(
                            width: 84,
                            child: TextField(
                              controller: _endTimes[weekday],
                              keyboardType: TextInputType.datetime,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(5),
                              ],
                              decoration: InputDecoration(
                                labelText: translateUiText(
                                  'Fin',
                                  Localizations.localeOf(context),
                                ),
                                hintText: translateUiText(
                                  '17:00',
                                  Localizations.localeOf(context),
                                ),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {
                                _weeklyHours.text = _scheduledHours()
                                    .toStringAsFixed(2);
                              }),
                            ),
                          ),
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: _breaks[weekday],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: translateUiText(
                                  'Descanso min',
                                  Localizations.localeOf(context),
                                ),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {
                                _weeklyHours.text = _scheduledHours()
                                    .toStringAsFixed(2);
                              }),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              if (_error != null) ...[
                const SizedBox(height: 10),
                _InlineNotice(message: _error!, isError: true),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const LocalizedText('Guardar cambios'),
        ),
      ],
    );
  }
}

class _PayHistoryImportDialog extends StatefulWidget {
  const _PayHistoryImportDialog();

  @override
  State<_PayHistoryImportDialog> createState() =>
      _PayHistoryImportDialogState();
}

class _PayHistoryImportDialogState extends State<_PayHistoryImportDialog> {
  final _csv = TextEditingController();

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Importar nómina histórica'),
      content: SizedBox(
        width: 600,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LocalizedText(
              'Pega datos de períodos de nómina. Formato CSV: inicio,fin,salario_regular_sin_horas_extra,pago_vacaciones,días_pagados. '
              'Ejemplo: 2026-10-05,2026-10-18,1600,64,10. No incluyas comisiones ni horas extra en salario regular.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _csv,
              minLines: 5,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: translateUiText(
                  'CSV de historial',
                  Localizations.localeOf(context),
                ),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _csv.text),
          child: const LocalizedText('Importar'),
        ),
      ],
    );
  }
}

class _SpecialShiftListDialog extends StatelessWidget {
  const _SpecialShiftListDialog({
    required this.employeeName,
    required this.shifts,
  });

  final String employeeName;
  final List<Map<String, dynamic>> shifts;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText('Turnos especiales · $employeeName'),
      content: SizedBox(
        width: 520,
        child: shifts.isEmpty
            ? const LocalizedText('No hay turnos especiales programados.')
            : ListView.separated(
                shrinkWrap: true,
                itemCount: shifts.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final shift = shifts[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: LocalizedText(
                      '${shift['shift_date']} · ${shift['start_time']}–${shift['end_time']}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: LocalizedText(
                      '${shift['location_name']}'
                      '${(shift['note'] as String?)?.isNotEmpty == true ? ' · ${shift['note']}' : ''}',
                    ),
                    trailing: IconButton(
                      tooltip: translateUiText(
                        'Cancelar turno especial',
                        Localizations.localeOf(context),
                      ),
                      icon: const Icon(Icons.event_busy_outlined),
                      onPressed: () =>
                          Navigator.pop(context, shift['id'] as int),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cerrar'),
        ),
      ],
    );
  }
}

class _SpecialShiftDialog extends StatefulWidget {
  const _SpecialShiftDialog({required this.employeeLocations});

  final List<Map<String, dynamic>> employeeLocations;

  @override
  State<_SpecialShiftDialog> createState() => _SpecialShiftDialogState();
}

class _SpecialShiftDialogState extends State<_SpecialShiftDialog> {
  final _date = TextEditingController();
  final _start = TextEditingController(text: '09:00');
  final _end = TextEditingController(text: '17:00');
  final _break = TextEditingController(text: '60');
  final _note = TextEditingController();
  late int _locationId = widget.employeeLocations.first['id'] as int;
  String? _error;

  @override
  void dispose() {
    _date.dispose();
    _start.dispose();
    _end.dispose();
    _break.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final date = _date.text.trim();
    final start = _start.text.trim();
    final end = _end.text.trim();
    final breakMinutes = int.tryParse(_break.text.trim());
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(start) ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(end) ||
        breakMinutes == null) {
      setState(() => _error = 'Revisa la fecha, las horas y el descanso.');
      return;
    }
    Navigator.pop(context, {
      'shift_date': date,
      'location_id': _locationId,
      'start_time': start,
      'end_time': end,
      'unpaid_break_minutes': breakMinutes,
      'note': _note.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Programar turno especial'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DatePickerField(controller: _date, label: 'Fecha (YYYY-MM-DD)'),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _locationId,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Sucursal',
                    Localizations.localeOf(context),
                  ),
                ),
                items: widget.employeeLocations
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _start,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Inicio',
                          Localizations.localeOf(context),
                        ),
                        hintText: translateUiText(
                          '09:00',
                          Localizations.localeOf(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _end,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Fin',
                          Localizations.localeOf(context),
                        ),
                        hintText: translateUiText(
                          '17:00',
                          Localizations.localeOf(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: _break,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Descanso',
                          Localizations.localeOf(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                maxLength: 255,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Nota opcional',
                    Localizations.localeOf(context),
                  ),
                ),
              ),
              if (_error != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: LocalizedText(
                    _error!,
                    style: const TextStyle(color: AppPalette.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const LocalizedText('Programar')),
      ],
    );
  }
}

class _EmployeeEditor extends StatefulWidget {
  const _EmployeeEditor({required this.locations});

  final List<Map<String, dynamic>> locations;

  @override
  State<_EmployeeEditor> createState() => _EmployeeEditorState();
}

class _EmployeeEditorState extends State<_EmployeeEditor> {
  final _nameController = TextEditingController();
  final Set<int> _selected = {};
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe el nombre del empleado.');
      return;
    }
    if (_selected.isEmpty) {
      setState(() => _error = 'Asigna al empleado a una o más sucursales.');
      return;
    }
    Navigator.pop(context, _NewEmployee(name, _selected.toList()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Añadir empleado'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Nombre completo',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              const LocalizedText(
                'Sucursales asignadas',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              ...widget.locations.map((location) {
                final id = location['id'] as int;
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _selected.contains(id),
                  title: LocalizedText(location['name'] as String),
                  subtitle: LocalizedText(location['address'] as String),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selected.add(id);
                      } else {
                        _selected.remove(id);
                      }
                      _error = null;
                    });
                  },
                );
              }),
              if (_error != null) ...[
                const SizedBox(height: 8),
                LocalizedText(
                  _error!,
                  style: const TextStyle(color: AppPalette.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const LocalizedText('Crear empleado'),
        ),
      ],
    );
  }
}

class _EmployeeLocationsEditor extends StatefulWidget {
  const _EmployeeLocationsEditor({
    required this.name,
    required this.locations,
    required this.selectedIds,
  });

  final String name;
  final List<Map<String, dynamic>> locations;
  final List<int> selectedIds;

  @override
  State<_EmployeeLocationsEditor> createState() =>
      _EmployeeLocationsEditorState();
}

class _EmployeeLocationsEditorState extends State<_EmployeeLocationsEditor> {
  late final Set<int> _selected = widget.selectedIds.toSet();
  String? _error;

  void _save() {
    if (_selected.isEmpty) {
      setState(() => _error = 'El empleado debe tener al menos una sucursal.');
      return;
    }
    Navigator.pop(context, _selected.toList());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Sucursales asignadas'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LocalizedText(
                widget.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ...widget.locations.map((location) {
                final id = location['id'] as int;
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _selected.contains(id),
                  title: LocalizedText(location['name'] as String),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selected.add(id);
                      } else {
                        _selected.remove(id);
                      }
                      _error = null;
                    });
                  },
                );
              }),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LocalizedText(
                    _error!,
                    style: const TextStyle(color: AppPalette.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const LocalizedText('Guardar')),
      ],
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
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        LocalizedText(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _CalendarCount extends StatelessWidget {
  const _CalendarCount({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarActionDialog extends StatefulWidget {
  const _CalendarActionDialog({
    required this.action,
    required this.date,
    required this.employees,
    required this.locations,
    required this.isAdmin,
    required this.locale,
  });

  final String action;
  final DateTime date;
  final List<Map<String, dynamic>> employees;
  final List<Map<String, dynamic>> locations;
  final bool isAdmin;
  final Locale locale;

  @override
  State<_CalendarActionDialog> createState() => _CalendarActionDialogState();
}

class _CalendarActionDialogState extends State<_CalendarActionDialog> {
  static const _allLocations = 'all';

  late final _reason = TextEditingController();
  late final _startDate = TextEditingController(text: _dateString(widget.date));
  late final _endDate = TextEditingController(text: _dateString(widget.date));
  late final _startTime = TextEditingController(text: '09:00');
  late final _endTime = TextEditingController(text: '17:00');
  late final _breakMinutes = TextEditingController(text: '0');
  late String _locationChoice = _initialLocationChoice();
  final Set<int> _selectedEmployeeIds = {};
  String? _error;

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _initialLocationChoice() {
    if (widget.isAdmin && widget.action != 'shift') return _allLocations;
    return widget.locations.isEmpty
        ? _allLocations
        : '${widget.locations.first['id']}';
  }

  String _t(String value) => translateUiText(value, widget.locale);

  int? get _locationId =>
      _locationChoice == _allLocations ? null : int.tryParse(_locationChoice);

  List<Map<String, dynamic>> get _eligibleEmployees {
    final locationId = _locationId;
    if (locationId == null) return widget.employees;
    return widget.employees.where((employee) {
      final locations = (employee['locations'] as List? ?? const [])
          .whereType<Map>();
      return locations.any((location) => location['id'] == locationId);
    }).toList();
  }

  @override
  void dispose() {
    _reason.dispose();
    _startDate.dispose();
    _endDate.dispose();
    _startTime.dispose();
    _endTime.dispose();
    _breakMinutes.dispose();
    super.dispose();
  }

  void _save() {
    final isClosure = widget.action == 'closure';
    final isDayOff = widget.action == 'day_off';
    final reason = _reason.text.trim();
    if (!isClosure && _selectedEmployeeIds.isEmpty) {
      setState(() => _error = _t('Select at least one employee.'));
      return;
    }
    if (_selectedEmployeeIds.length > 500) {
      setState(() => _error = _t('Select no more than 500 employees at once.'));
      return;
    }
    if ((isClosure || isDayOff) && reason.isEmpty) {
      setState(() => _error = _t('Enter a reason for this calendar change.'));
      return;
    }
    if (isClosure &&
        (_startDate.text.trim().isEmpty ||
            _endDate.text.trim().isEmpty ||
            _endDate.text.trim().compareTo(_startDate.text.trim()) < 0)) {
      setState(() => _error = _t('Enter a valid closure date range.'));
      return;
    }
    if (widget.action == 'shift') {
      final start = _timeMinutes(_startTime.text);
      final end = _timeMinutes(_endTime.text);
      final breakValue = int.tryParse(_breakMinutes.text.trim());
      if (start == null ||
          end == null ||
          end <= start ||
          breakValue == null ||
          breakValue < 0 ||
          breakValue >= end - start) {
        setState(
          () => _error = _t('Enter valid shift times and break duration.'),
        );
        return;
      }
    }
    final employeeIds = _selectedEmployeeIds.toList()..sort();
    if (isClosure) {
      Navigator.pop(context, {
        'start_date': _startDate.text.trim(),
        'end_date': _endDate.text.trim(),
        'reason': reason,
        'location_id': _locationId,
      });
    } else if (isDayOff) {
      Navigator.pop(context, {
        'employee_ids': employeeIds,
        'shift_date': _dateString(widget.date),
        'reason': reason,
        'location_id': _locationId,
      });
    } else {
      Navigator.pop(context, {
        'employee_ids': employeeIds,
        'shift_date': _dateString(widget.date),
        'location_id': _locationId,
        'start_time': _startTime.text.trim(),
        'end_time': _endTime.text.trim(),
        'unpaid_break_minutes': int.parse(_breakMinutes.text.trim()),
        'note': reason.isEmpty ? null : reason,
      });
    }
  }

  int? _timeMinutes(String value) {
    final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  @override
  Widget build(BuildContext context) {
    final isClosure = widget.action == 'closure';
    final isDayOff = widget.action == 'day_off';
    final title = switch (widget.action) {
      'shift' => 'Asignar turno',
      'day_off' => 'Asignar día libre',
      _ => 'Cerrar empresa o sucursal',
    };
    final eligibleEmployees = _eligibleEmployees;
    return AlertDialog(
      title: Text(_t(title)),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isClosure) ...[
                _DatePickerField(
                  controller: _startDate,
                  label: 'Fecha inicial',
                ),
                const SizedBox(height: 10),
                _DatePickerField(controller: _endDate, label: 'Fecha final'),
              ] else
                Text(
                  '${_t('Date')}: ${_dateString(widget.date)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              const SizedBox(height: 12),
              if (widget.locations.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _locationChoice,
                  decoration: InputDecoration(
                    labelText: _t(
                      widget.action == 'shift'
                          ? 'Work location'
                          : 'Apply to location',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    if (widget.isAdmin && widget.action != 'shift')
                      DropdownMenuItem(
                        value: _allLocations,
                        child: Text(_t('All locations')),
                      ),
                    ...widget.locations.map(
                      (location) => DropdownMenuItem(
                        value: '${location['id']}',
                        child: Text(location['name'] as String? ?? ''),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _locationChoice = value;
                      final eligibleIds = _eligibleEmployees
                          .map((employee) => employee['id'] as int)
                          .toSet();
                      _selectedEmployeeIds.removeWhere(
                        (id) => !eligibleIds.contains(id),
                      );
                    });
                  },
                ),
              if (!isClosure) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_t('Employees')} (${_selectedEmployeeIds.length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    TextButton(
                      onPressed: eligibleEmployees.isEmpty
                          ? null
                          : () => setState(() {
                              _selectedEmployeeIds
                                ..clear()
                                ..addAll(
                                  eligibleEmployees.map(
                                    (employee) => employee['id'] as int,
                                  ),
                                );
                            }),
                      child: Text(_t('Select all')),
                    ),
                    TextButton(
                      onPressed: () => setState(_selectedEmployeeIds.clear),
                      child: Text(_t('Clear')),
                    ),
                  ],
                ),
                SizedBox(
                  height: 190,
                  child: eligibleEmployees.isEmpty
                      ? Center(
                          child: Text(_t('No employees are assigned here.')),
                        )
                      : ListView(
                          children: [
                            for (final employee in eligibleEmployees)
                              CheckboxListTile(
                                dense: true,
                                value: _selectedEmployeeIds.contains(
                                  employee['id'],
                                ),
                                title: Text(
                                  employee['full_name'] as String? ?? '',
                                ),
                                onChanged: (selected) {
                                  final id = employee['id'] as int;
                                  setState(() {
                                    if (selected == true) {
                                      _selectedEmployeeIds.add(id);
                                    } else {
                                      _selectedEmployeeIds.remove(id);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                ),
              ],
              if (widget.action == 'shift') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _startTime,
                        keyboardType: TextInputType.datetime,
                        decoration: InputDecoration(
                          labelText: _t('Start time (HH:mm)'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _endTime,
                        keyboardType: TextInputType.datetime,
                        decoration: InputDecoration(
                          labelText: _t('End time (HH:mm)'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _breakMinutes,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('Unpaid break (minutes)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              if (isClosure || isDayOff || widget.action == 'shift') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _reason,
                  maxLength: 255,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: _t(
                      widget.action == 'shift' ? 'Note (optional)' : 'Reason',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(
          onPressed: widget.locations.isEmpty ? null : _save,
          child: Text(_t('Save')),
        ),
      ],
    );
  }
}

class _ShiftBreakReviewDialog extends StatefulWidget {
  const _ShiftBreakReviewDialog({
    required this.employeeName,
    required this.locationName,
    required this.breaks,
    required this.trackingComplete,
    required this.shiftOpen,
    required this.canModify,
    required this.locale,
  });

  final String employeeName;
  final String locationName;
  final List<Map<String, dynamic>> breaks;
  final bool trackingComplete;
  final bool shiftOpen;
  final bool canModify;
  final Locale locale;

  @override
  State<_ShiftBreakReviewDialog> createState() =>
      _ShiftBreakReviewDialogState();
}

class _ShiftBreakReviewDialogState extends State<_ShiftBreakReviewDialog> {
  final _reason = TextEditingController();
  late bool _trackingComplete = widget.trackingComplete;
  String? _error;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _saveTrackingStatus() {
    if (_trackingComplete == widget.trackingComplete) {
      Navigator.pop(context);
      return;
    }
    final reason = _reason.text.trim();
    if (reason.length < 5) {
      setState(() => _error = _t('Enter a reason of at least 5 characters.'));
      return;
    }
    Navigator.pop(context, {
      'action': 'tracking',
      'complete': _trackingComplete,
      'reason': reason,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '${_t('Review breaks')} · ${widget.employeeName}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.locationName} · ${_t('Breaks are unpaid only when explicitly classified as unpaid.')}',
              ),
              const SizedBox(height: 10),
              if (widget.breaks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_t('No breaks recorded for this shift.')),
                )
              else
                for (final breakData in widget.breaks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.free_breakfast_outlined),
                    title: Text(
                      '${breakData['started_at_local_edit']} – '
                      '${breakData['ended_at_local_edit'] ?? _t('En curso')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${_t(_breakClassificationLabel(breakData['payment_classification'] as String?))}'
                      '${breakData['classification_note'] is String ? ' · ${breakData['classification_note']}' : ''}',
                    ),
                    trailing: IconButton(
                      tooltip: _t('Edit break'),
                      onPressed: widget.shiftOpen || !widget.canModify
                          ? null
                          : () => Navigator.pop(context, {
                              'action': 'edit',
                              'break': breakData,
                            }),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
              const Divider(),
              if (widget.canModify) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_t('Break records complete')),
                  subtitle: Text(
                    _t(
                      'Confirm that every break taken during this shift is recorded.',
                    ),
                  ),
                  value: _trackingComplete,
                  onChanged: widget.shiftOpen
                      ? null
                      : (value) => setState(() => _trackingComplete = value),
                ),
                TextField(
                  controller: _reason,
                  maxLength: 500,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: _t('Reason for break review'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: widget.shiftOpen
                        ? null
                        : () => Navigator.pop(context, {'action': 'add'}),
                    icon: const Icon(Icons.add),
                    label: Text(_t('Add break')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        if (widget.canModify)
          FilledButton(
            onPressed: widget.shiftOpen ? null : _saveTrackingStatus,
            child: Text(_t('Save break review')),
          ),
      ],
    );
  }

  String _breakClassificationLabel(String? classification) =>
      switch (classification) {
        'paid' => 'Paid',
        'unpaid' => 'Unpaid',
        _ => 'Unclassified',
      };
}

class _ShiftBreakEditDialog extends StatefulWidget {
  const _ShiftBreakEditDialog({
    required this.locale,
    required this.timezone,
    required this.date,
    this.breakData,
  });

  final Locale locale;
  final String timezone;
  final String date;
  final Map<String, dynamic>? breakData;

  @override
  State<_ShiftBreakEditDialog> createState() => _ShiftBreakEditDialogState();
}

class _ShiftBreakEditDialogState extends State<_ShiftBreakEditDialog> {
  late final _startDate = TextEditingController(
    text: _dateTimePart('started_at_local_edit', dateFallback: widget.date),
  );
  late final _startTime = TextEditingController(
    text: _timePart('started_at_local_edit', fallback: '12:00'),
  );
  late final _endDate = TextEditingController(
    text: _dateTimePart('ended_at_local_edit', dateFallback: widget.date),
  );
  late final _endTime = TextEditingController(
    text: _timePart('ended_at_local_edit', fallback: '12:30'),
  );
  late final _reason = TextEditingController();
  late String _classification =
      widget.breakData?['payment_classification'] as String? ?? 'unclassified';
  String? _error;

  String _t(String value) => translateUiText(value, widget.locale);

  String _dateTimePart(String key, {required String dateFallback}) {
    final value = widget.breakData?[key] as String?;
    return value == null ? dateFallback : value.split('T').first;
  }

  String _timePart(String key, {required String fallback}) {
    final value = widget.breakData?[key] as String?;
    if (value == null || !value.contains('T')) return fallback;
    return value.split('T').last.substring(0, 5);
  }

  @override
  void dispose() {
    _startDate.dispose();
    _startTime.dispose();
    _endDate.dispose();
    _endTime.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final reason = _reason.text.trim();
    final startedAt = '${_startDate.text.trim()}T${_startTime.text.trim()}:00';
    final endedAt = '${_endDate.text.trim()}T${_endTime.text.trim()}:00';
    final start = DateTime.tryParse(startedAt);
    final end = DateTime.tryParse(endedAt);
    if (start == null ||
        end == null ||
        !end.isAfter(start) ||
        reason.length < 5) {
      setState(() => _error = _t('Enter valid break times and a reason.'));
      return;
    }
    Navigator.pop(context, {
      'started_at': startedAt,
      'ended_at': endedAt,
      'payment_classification': _classification,
      'reason': reason,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_t(widget.breakData == null ? 'Add break' : 'Edit break')),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DatePickerField(
                controller: _startDate,
                label: 'Break start date',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _startTime,
                decoration: InputDecoration(
                  labelText: _t('Break start time (HH:mm)'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              _DatePickerField(controller: _endDate, label: 'Break end date'),
              const SizedBox(height: 8),
              TextField(
                controller: _endTime,
                decoration: InputDecoration(
                  labelText: _t('Break end time (HH:mm)'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_t('Location time zone')}: ${widget.timezone}',
                style: const TextStyle(color: AppPalette.textMuted),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _classification,
                decoration: InputDecoration(
                  labelText: _t('Payment classification'),
                  border: const OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'unclassified',
                    child: LocalizedText('Unclassified'),
                  ),
                  DropdownMenuItem(value: 'paid', child: LocalizedText('Paid')),
                  DropdownMenuItem(
                    value: 'unpaid',
                    child: LocalizedText('Unpaid'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _classification = value);
                  }
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reason,
                maxLength: 500,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _t('Reason'),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(_t('Save'))),
      ],
    );
  }
}

class _EmployeeLocationValidationDialog extends StatefulWidget {
  const _EmployeeLocationValidationDialog({
    required this.employeeName,
    required this.locations,
    required this.locale,
  });

  final String employeeName;
  final List<Map<String, dynamic>> locations;
  final Locale locale;

  @override
  State<_EmployeeLocationValidationDialog> createState() =>
      _EmployeeLocationValidationDialogState();
}

class _EmployeeLocationValidationDialogState
    extends State<_EmployeeLocationValidationDialog> {
  late String _selection = _initialSelection();

  String _initialSelection() {
    final overrides = widget.locations
        .map((location) => location['override'])
        .toSet();
    if (overrides.length != 1) return 'inherit';
    return switch (overrides.single) {
      true => 'required',
      false => 'not_required',
      _ => 'inherit',
    };
  }

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${_t('Location validation')}: ${widget.employeeName}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('This setting applies to all of this employee’s locations.'),
              ),
              const SizedBox(height: 12),
              for (final location in widget.locations)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(location['name'] as String? ?? ''),
                  subtitle: Text(
                    '${_t('Effective')}: ${_t(location['effective_required'] == true ? 'Required' : 'Not required')}',
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              const Divider(),
              RadioGroup<String>(
                groupValue: _selection,
                onChanged: (value) {
                  if (value != null) setState(() => _selection = value);
                },
                child: Column(
                  children: [
                    for (final option in const [
                      ('inherit', 'Use location or organization default'),
                      ('required', 'Require GPS'),
                      ('not_required', 'Do not require GPS'),
                    ])
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_t(option.$2)),
                        value: option.$1,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(
          onPressed: widget.locations.isEmpty
              ? null
              : () => Navigator.pop(context, _selection),
          child: Text(_t('Save')),
        ),
      ],
    );
  }
}

class _LocationEditor extends StatefulWidget {
  const _LocationEditor({
    this.location,
    this.locationValidationAvailable = false,
    this.clockInPhotoAvailable = false,
  });

  final Map<String, dynamic>? location;
  final bool locationValidationAvailable;
  final bool clockInPhotoAvailable;

  @override
  State<_LocationEditor> createState() => _LocationEditorState();
}

class _LocationEditorState extends State<_LocationEditor> {
  static const _defaultRadiusMeters = 500.0;
  static const _defaultMaxAccuracyMeters = 100.0;

  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _province;
  late final TextEditingController _country;
  late final TextEditingController _postalCode;
  late final TextEditingController _timezone;
  late final AddressGeocodingService _geocodingService;
  late final double _radiusMeters;
  late final double _maxAccuracyMeters;
  double? _latitude;
  double? _longitude;
  String? _resolvedAddress;
  Timer? _geocodingTimer;
  bool _isActive = true;
  bool _isGeocoding = false;
  String _jurisdiction = 'ON';
  late String _lastSuggestedTimezone;
  String _quebecEasterHoliday = 'good_friday';
  String _locationValidationMode = 'inherit';
  String _clockInPhotoMode = 'inherit';
  String? _error;

  @override
  void initState() {
    super.initState();
    final location = widget.location ?? const <String, dynamic>{};
    _name = TextEditingController(text: location['name'] as String? ?? '');
    final existingAddress = _parseExistingAddress(
      location['address'] as String? ?? '',
    );
    _address = TextEditingController(text: existingAddress.address);
    _city = TextEditingController(text: existingAddress.city);
    _province = TextEditingController(text: existingAddress.province);
    _lastSuggestedTimezone = inferLocationTimezone(_province.text);
    _country = TextEditingController(
      text: existingAddress.country.isEmpty
          ? 'Canada'
          : existingAddress.country,
    );
    _postalCode = TextEditingController(text: existingAddress.postalCode);
    _latitude = (location['latitude'] as num?)?.toDouble();
    _longitude = (location['longitude'] as num?)?.toDouble();
    if (_latitude != null && _longitude != null) {
      _resolvedAddress = _addressParts.displayAddress;
    }
    _radiusMeters =
        (location['radius_meters'] as num?)?.toDouble() ?? _defaultRadiusMeters;
    _maxAccuracyMeters =
        (location['max_accuracy_meters'] as num?)?.toDouble() ??
        _defaultMaxAccuracyMeters;
    _geocodingService = AddressGeocodingService();
    _jurisdiction = location['jurisdiction'] as String? ?? 'ON';
    if (_province.text.trim().isNotEmpty) {
      _jurisdiction = inferLocationJurisdiction(_province.text);
    }
    _timezone = TextEditingController(
      text:
          location['timezone'] as String? ??
          inferLocationTimezone(_province.text),
    );
    _quebecEasterHoliday =
        location['quebec_easter_holiday'] as String? ?? 'good_friday';
    _locationValidationMode =
        switch (location['location_verification_required']) {
          true => 'required',
          false => 'not_required',
          _ => 'inherit',
        };
    _clockInPhotoMode = switch (location['clock_in_photo_required']) {
      true => 'required',
      false => 'not_required',
      _ => 'inherit',
    };
    _isActive = location['is_active'] as bool? ?? true;
    for (final controller in [
      _address,
      _city,
      _province,
      _country,
      _postalCode,
    ]) {
      controller.addListener(_onLocationFieldChanged);
    }
  }

  @override
  void dispose() {
    _geocodingTimer?.cancel();
    _name.dispose();
    _address.dispose();
    _city.dispose();
    _province.dispose();
    _country.dispose();
    _postalCode.dispose();
    _timezone.dispose();
    _geocodingService.dispose();
    super.dispose();
  }

  LocationAddressParts get _addressParts => LocationAddressParts(
    address: _address.text.trim(),
    city: _city.text.trim(),
    province: _province.text.trim(),
    country: _country.text.trim(),
    postalCode: _postalCode.text.trim(),
  );

  static LocationAddressParts _parseExistingAddress(String value) {
    final parts = value
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return const LocationAddressParts(
        address: '',
        city: '',
        province: '',
        country: 'Canada',
        postalCode: '',
      );
    }
    if (parts.length == 1) {
      return LocationAddressParts(
        address: parts.first,
        city: '',
        province: '',
        country: 'Canada',
        postalCode: '',
      );
    }
    if (parts.length == 2) {
      return LocationAddressParts(
        address: parts[0],
        city: parts[1],
        province: '',
        country: 'Canada',
        postalCode: '',
      );
    }
    if (parts.length == 3) {
      final possibleCountry = parts[2].toLowerCase();
      if (possibleCountry == 'canada' ||
          possibleCountry == 'canadá' ||
          possibleCountry == 'united states' ||
          possibleCountry == 'usa') {
        return LocationAddressParts(
          address: parts[0],
          city: parts[1],
          province: '',
          country: parts[2],
          postalCode: '',
        );
      }
      return LocationAddressParts(
        address: parts[0],
        city: parts[1],
        province: parts[2],
        country: 'Canada',
        postalCode: '',
      );
    }

    var province = parts[2];
    var postalCode = '';
    final postalMatch = RegExp(
      r'\b([A-Za-z]\d[A-Za-z]\s?\d[A-Za-z]\d)\b',
      caseSensitive: false,
    ).firstMatch(province);
    if (postalMatch != null) {
      postalCode = postalMatch.group(1)!.replaceAll(RegExp(r'\s+'), ' ');
      province = province
          .replaceRange(postalMatch.start, postalMatch.end, '')
          .trim();
    }
    return LocationAddressParts(
      address: parts[0],
      city: parts[1],
      province: province,
      country: parts[3],
      postalCode: postalCode,
    );
  }

  void _onLocationFieldChanged() {
    final displayAddress = _addressParts.displayAddress;
    if (_resolvedAddress != null && displayAddress != _resolvedAddress) {
      _latitude = null;
      _longitude = null;
      _resolvedAddress = null;
    }

    final province = _province.text.trim();
    if (province.isNotEmpty) {
      final jurisdiction = inferLocationJurisdiction(province);
      if (_jurisdiction != jurisdiction) {
        _jurisdiction = jurisdiction;
      }
      _timezone.text = timezoneForProvinceChange(
        _timezone.text,
        _lastSuggestedTimezone,
        province,
      );
      _lastSuggestedTimezone = inferLocationTimezone(province);
    }
    if (mounted) {
      setState(() => _error = null);
    }

    _geocodingTimer?.cancel();
    final parts = _addressParts;
    if (parts.address.isEmpty ||
        parts.city.isEmpty ||
        parts.province.isEmpty ||
        parts.country.isEmpty) {
      return;
    }
    _geocodingTimer = Timer(
      const Duration(milliseconds: 900),
      _findCoordinates,
    );
  }

  Future<bool> _findCoordinates() async {
    final parts = _addressParts;
    if (parts.address.isEmpty ||
        parts.city.isEmpty ||
        parts.province.isEmpty ||
        parts.country.isEmpty) {
      if (mounted) {
        setState(
          () => _error = 'Completa la dirección, ciudad, provincia y país.',
        );
      }
      return false;
    }
    if (_resolvedAddress == parts.displayAddress &&
        _latitude != null &&
        _longitude != null) {
      return true;
    }

    setState(() {
      _isGeocoding = true;
      _error = null;
    });
    final geocodingQuery = parts.geocodingQuery;
    try {
      final result = await _geocodingService.findCoordinates(geocodingQuery);
      if (!mounted) return false;
      if (_addressParts.geocodingQuery != geocodingQuery) {
        setState(() {
          _error =
              'La dirección cambió durante la búsqueda. Vuelve a buscarla.';
        });
        return false;
      }
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
        _resolvedAddress = _addressParts.displayAddress;
      });
      return true;
    } on AddressGeocodingException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return false;
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _save() async {
    final parts = _addressParts;
    if (_name.text.trim().isEmpty ||
        parts.address.isEmpty ||
        parts.city.isEmpty ||
        parts.province.isEmpty ||
        parts.country.isEmpty) {
      setState(() => _error = 'Completa el nombre y la dirección.');
      return;
    }
    if (_timezone.text.trim().isEmpty) {
      setState(() => _error = 'Selecciona una zona horaria válida.');
      return;
    }
    if (!await _findCoordinates()) {
      return;
    }
    if (_latitude == null ||
        _longitude == null ||
        _resolvedAddress != parts.displayAddress) {
      setState(() => _error = 'No fue posible obtener las coordenadas.');
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, {
      'name': _name.text.trim(),
      'address': parts.displayAddress,
      'latitude': _latitude,
      'longitude': _longitude,
      'radius_meters': _radiusMeters,
      'max_accuracy_meters': _maxAccuracyMeters,
      'location_verification_required': switch (_locationValidationMode) {
        'required' => true,
        'not_required' => false,
        _ => null,
      },
      'clock_in_photo_required': switch (_clockInPhotoMode) {
        'required' => true,
        'not_required' => false,
        _ => null,
      },
      'timezone': _timezone.text.trim(),
      'jurisdiction': _jurisdiction,
      'quebec_easter_holiday': _quebecEasterHoliday,
      if (widget.location != null) 'is_active': _isActive,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText(
        widget.location == null ? 'Nueva sucursal' : 'Editar sucursal',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Nombre',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _address,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Dirección',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _city,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Ciudad',
                          Localizations.localeOf(context),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _province,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Provincia',
                          Localizations.localeOf(context),
                        ),
                        hintText: 'Ontario',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _country,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'País',
                          Localizations.localeOf(context),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _postalCode,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Código postal',
                          Localizations.localeOf(context),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              if (_isGeocoding) ...[
                const SizedBox(height: 10),
                const Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: LocalizedText(
                        'Buscando dirección automáticamente...',
                      ),
                    ),
                  ],
                ),
              ],
              if (_latitude != null && _longitude != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: LocalizedText(
                    'Coordenadas: ${_latitude!.toStringAsFixed(6)}, '
                    '${_longitude!.toStringAsFixed(6)}',
                    style: const TextStyle(color: AppPalette.textMuted),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: LocalizedText(
                  'Geocerca: radio de ${_radiusMeters.toStringAsFixed(0)} m · '
                  'precisión máxima de ${_maxAccuracyMeters.toStringAsFixed(0)} m',
                  style: const TextStyle(color: AppPalette.textMuted),
                ),
              ),
              if (widget.locationValidationAvailable) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _locationValidationMode,
                  decoration: const InputDecoration(
                    label: LocalizedText('Validación GPS para esta sucursal'),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'inherit',
                      child: LocalizedText('Usar la política heredada'),
                    ),
                    DropdownMenuItem(
                      value: 'required',
                      child: LocalizedText('GPS obligatorio'),
                    ),
                    DropdownMenuItem(
                      value: 'not_required',
                      child: LocalizedText('GPS no requerido'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _locationValidationMode = value);
                    }
                  },
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LocalizedText(
                    'La validación GPS no está incluida en el plan actual.',
                  ),
                ),
              if (widget.clockInPhotoAvailable) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _clockInPhotoMode,
                  decoration: const InputDecoration(
                    label: LocalizedText('Photo of employee at clock-in'),
                    helperText:
                        'If required, the employee must accept a photo to start a shift.',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'inherit',
                      child: LocalizedText(
                        'Usar la política de la organización',
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'required',
                      child: LocalizedText('Photo mandatory'),
                    ),
                    DropdownMenuItem(
                      value: 'not_required',
                      child: LocalizedText('Photo not required'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _clockInPhotoMode = value);
                    }
                  },
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LocalizedText(
                    'Clock-in photo verification is not included in the current plan.',
                  ),
                ),
              const Align(
                alignment: Alignment.centerLeft,
                child: LocalizedText(
                  'Búsqueda de direcciones con OpenStreetMap.',
                  style: TextStyle(color: AppPalette.textMuted, fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _timezone,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Zona horaria',
                    Localizations.localeOf(context),
                  ),
                  hintText: translateUiText(
                    'America/Toronto',
                    Localizations.localeOf(context),
                  ),
                  helperText: translateUiText(
                    'Zona sugerida por provincia; comprueba y corrige si es necesario.',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _jurisdiction,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Jurisdicción de empleo',
                    Localizations.localeOf(context),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ON',
                    child: LocalizedText('Ontario'),
                  ),
                  DropdownMenuItem(value: 'QC', child: LocalizedText('Quebec')),
                  DropdownMenuItem(
                    value: 'BC',
                    child: LocalizedText('British Columbia'),
                  ),
                  DropdownMenuItem(
                    value: 'AB',
                    child: LocalizedText('Alberta'),
                  ),
                  DropdownMenuItem(
                    value: 'MB',
                    child: LocalizedText('Manitoba'),
                  ),
                  DropdownMenuItem(
                    value: 'SK',
                    child: LocalizedText('Saskatchewan'),
                  ),
                  DropdownMenuItem(
                    value: 'NS',
                    child: LocalizedText('Nova Scotia'),
                  ),
                  DropdownMenuItem(
                    value: 'NB',
                    child: LocalizedText('New Brunswick'),
                  ),
                  DropdownMenuItem(
                    value: 'PE',
                    child: LocalizedText('Prince Edward Island'),
                  ),
                  DropdownMenuItem(
                    value: 'NL',
                    child: LocalizedText('Newfoundland and Labrador'),
                  ),
                  DropdownMenuItem(
                    value: 'NT',
                    child: LocalizedText('Northwest Territories'),
                  ),
                  DropdownMenuItem(
                    value: 'NU',
                    child: LocalizedText('Nunavut'),
                  ),
                  DropdownMenuItem(value: 'YT', child: LocalizedText('Yukon')),
                  DropdownMenuItem(
                    value: 'FE',
                    child: LocalizedText('Federal'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _jurisdiction = value);
                },
              ),
              if (_jurisdiction == 'QC') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _quebecEasterHoliday,
                  decoration: InputDecoration(
                    labelText: translateUiText(
                      'Feriado de Pascua aplicable',
                      Localizations.localeOf(context),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'good_friday',
                      child: LocalizedText('Good Friday'),
                    ),
                    DropdownMenuItem(
                      value: 'easter_monday',
                      child: LocalizedText('Easter Monday'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _quebecEasterHoliday = value);
                    }
                  },
                ),
              ],
              if (widget.location != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isActive,
                  title: const LocalizedText('Sucursal activa'),
                  onChanged: (value) => setState(() => _isActive = value),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: LocalizedText(
                    _error!,
                    style: const TextStyle(color: AppPalette.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const LocalizedText('Guardar')),
      ],
    );
  }
}

class _ShiftAdjustment {
  const _ShiftAdjustment({
    required this.clockedInAt,
    required this.clockedOutAt,
    required this.reason,
  });

  final String clockedInAt;
  final String? clockedOutAt;
  final String reason;
}

class _ShiftAdjustmentEditor extends StatefulWidget {
  const _ShiftAdjustmentEditor({required this.shift});

  final Map<String, dynamic> shift;

  @override
  State<_ShiftAdjustmentEditor> createState() => _ShiftAdjustmentEditorState();
}

class _ShiftAdjustmentEditorState extends State<_ShiftAdjustmentEditor> {
  late final TextEditingController _clockInDate;
  late final TextEditingController _clockInTime;
  late final TextEditingController _clockOutDate;
  late final TextEditingController _clockOutTime;
  final _reason = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final (clockInDate, clockInTime) = _dateAndTime(
      widget.shift['clocked_in_at_edit'] as String?,
    );
    final (clockOutDate, clockOutTime) = _dateAndTime(
      widget.shift['clocked_out_at_edit'] as String?,
    );
    _clockInDate = TextEditingController(text: clockInDate);
    _clockInTime = TextEditingController(text: clockInTime);
    _clockOutDate = TextEditingController(text: clockOutDate);
    _clockOutTime = TextEditingController(text: clockOutTime);
  }

  (String, String) _dateAndTime(String? value) {
    final match = RegExp(
      r'^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2})',
    ).firstMatch(value ?? '');
    if (match == null) return ('', '');
    return (match.group(1)!, match.group(2)!);
  }

  @override
  void dispose() {
    _clockInDate.dispose();
    _clockInTime.dispose();
    _clockOutDate.dispose();
    _clockOutTime.dispose();
    _reason.dispose();
    super.dispose();
  }

  String? _localTimestamp({
    required String date,
    required String time,
    bool optional = false,
  }) {
    if (optional && date.isEmpty && time.isEmpty) return null;
    final parsedDate = DateTime.tryParse(date);
    if (parsedDate == null ||
        '${parsedDate.year.toString().padLeft(4, '0')}-'
                '${parsedDate.month.toString().padLeft(2, '0')}-'
                '${parsedDate.day.toString().padLeft(2, '0')}' !=
            date ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
      return null;
    }
    return '${date}T$time:00';
  }

  void _save() {
    final clockIn = _localTimestamp(
      date: _clockInDate.text.trim(),
      time: _clockInTime.text.trim(),
    );
    final clockOut = _localTimestamp(
      date: _clockOutDate.text.trim(),
      time: _clockOutTime.text.trim(),
      optional: true,
    );
    if (clockIn == null ||
        (clockOut == null &&
            (_clockOutDate.text.trim().isNotEmpty ||
                _clockOutTime.text.trim().isNotEmpty))) {
      setState(() => _error = 'Revisa las fechas y horas del turno.');
      return;
    }
    if (_reason.text.trim().length < 5) {
      setState(() => _error = 'Describe el motivo de la corrección.');
      return;
    }
    Navigator.pop(
      context,
      _ShiftAdjustment(
        clockedInAt: clockIn,
        clockedOutAt: clockOut,
        reason: _reason.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const LocalizedText('Corregir turno'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LocalizedText(
                '${widget.shift['employee_name']} · ${widget.shift['location_name']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _DatePickerField(
                      controller: _clockInDate,
                      label: 'Fecha de entrada',
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _clockInTime,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Hora (HH:mm)',
                          Localizations.localeOf(context),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DatePickerField(
                      controller: _clockOutDate,
                      label: 'Fecha de salida (opcional)',
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _clockOutTime,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: InputDecoration(
                        labelText: translateUiText(
                          'Hora (HH:mm)',
                          Localizations.localeOf(context),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${translateUiText('Zona horaria de la sucursal', Localizations.localeOf(context))}: '
                '${widget.shift['timezone'] ?? 'UTC'}',
                style: const TextStyle(
                  color: AppPalette.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: translateUiText(
                    'Motivo obligatorio',
                    Localizations.localeOf(context),
                  ),
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                LocalizedText(
                  _error!,
                  style: const TextStyle(color: AppPalette.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const LocalizedText('Guardar corrección'),
        ),
      ],
    );
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  Future<void> _selectDate(BuildContext context) async {
    final firstDate = DateTime(1900);
    final lastDate = DateTime(2100);
    final today = DateTime.now();
    final current = DateTime.tryParse(controller.text.trim()) ?? today;
    final selectedDate = DateTime(current.year, current.month, current.day);
    final initialDate = selectedDate.isBefore(firstDate)
        ? firstDate
        : selectedDate.isAfter(lastDate)
        ? lastDate
        : selectedDate;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (date == null) return;
    controller.text =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return TextField(
      controller: controller,
      readOnly: true,
      onTap: () => _selectDate(context),
      decoration: InputDecoration(
        labelText: translateUiText(label, locale),
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: translateUiText('Seleccionar fecha', locale),
          onPressed: () => _selectDate(context),
          icon: const Icon(Icons.calendar_today_outlined),
        ),
      ),
    );
  }
}

class _AdminShiftSummaryTile extends StatefulWidget {
  const _AdminShiftSummaryTile({
    required this.api,
    required this.shift,
    required this.locale,
    required this.revision,
    required this.canLoadSummary,
    required this.canViewPay,
    required this.onAdjust,
    required this.onShowHistory,
    required this.onReviewBreaks,
    super.key,
  });

  final AdminApi api;
  final Map<String, dynamic> shift;
  final Locale locale;
  final int revision;
  final bool canLoadSummary;
  final bool canViewPay;
  final Future<void> Function() onAdjust;
  final Future<void> Function() onShowHistory;
  final Future<void> Function() onReviewBreaks;

  @override
  State<_AdminShiftSummaryTile> createState() => _AdminShiftSummaryTileState();
}

class _AdminShiftSummaryTileState extends State<_AdminShiftSummaryTile> {
  Map<String, dynamic>? _summary;
  bool _expanded = false;
  bool _loading = false;
  bool _loadingPhoto = false;
  String? _error;
  String? _photoError;
  int _summaryRequestId = 0;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void didUpdateWidget(covariant _AdminShiftSummaryTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision && _expanded) {
      _summaryRequestId++;
      _summary = null;
      _error = null;
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    if (!widget.canLoadSummary) return;
    final requestId = ++_summaryRequestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await widget.api.shiftSummary(
        (widget.shift['id'] as num).toInt(),
      );
      if (!mounted || requestId != _summaryRequestId) return;
      setState(() => _summary = summary);
    } on AdminApiException catch (error) {
      if (mounted && requestId == _summaryRequestId) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted && requestId == _summaryRequestId) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _runAndReload(Future<void> Function() action) async {
    await action();
    if (!mounted) return;
    await _loadSummary();
  }

  Future<void> _viewClockInPhoto() async {
    if (_loadingPhoto) return;
    setState(() {
      _loadingPhoto = true;
      _photoError = null;
    });
    Uint8List? photoBytes;
    try {
      photoBytes = await widget.api.shiftPhoto(
        (widget.shift['id'] as num).toInt(),
      );
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _photoError = error.message);
    } finally {
      if (mounted) setState(() => _loadingPhoto = false);
    }
    if (!mounted || photoBytes == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SizedBox(
            width: 720,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _t('Clock-in photo'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: _t('Close'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.65,
                  ),
                  child: Center(
                    child: Semantics(
                      image: true,
                      label: _t('Employee clock-in photo'),
                      child: Image.memory(photoBytes!, fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                LocalizedText(
                  '${_t('Captured')}: ${_summary?['photo_captured_at_utc'] ?? '—'} · '
                  '${_t('Automatically deleted')}: ${_summary?['photo_expires_at_utc'] ?? '—'}',
                  style: const TextStyle(
                    color: AppPalette.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _clockRange() {
    final startValue = widget.shift['clocked_in_at_local'] as String? ?? '—';
    final endValue = widget.shift['clocked_out_at_local'] as String?;
    final startParts = startValue.split(' ');
    final endParts = endValue?.split(' ') ?? const <String>[];
    final startDate = startParts.isNotEmpty ? startParts[0] : '—';
    final startTime = _clockTime(startParts);
    if (endParts.length < 2) {
      return '$startDate · $startTime · ${_t('En curso')}';
    }
    final endDate = endParts[0];
    final endTime = _clockTime(endParts);
    final sameDate = startDate == endDate;
    return sameDate
        ? '$startDate · $startTime → $endTime'
        : '$startDate · $startTime → $endDate · $endTime';
  }

  String _clockTime(List<String> parts) {
    if (parts.length < 2) return '—';
    final value = parts[1];
    return value.substring(0, value.length >= 5 ? 5 : value.length);
  }

  String _amount(dynamic value) {
    if (value is! num) return _t('Unavailable');
    return 'CAD ${value.toStringAsFixed(2)}';
  }

  String _hours(dynamic value) =>
      value is num ? '${value.toStringAsFixed(2)} h' : _t('Unavailable');

  Widget _metric(String label, String value, {bool emphasize = false}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 120, maxWidth: 210),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: emphasize ? AppPalette.tealDeep : AppPalette.text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          LocalizedText(
            label,
            style: const TextStyle(color: AppPalette.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _methodLine(
    String label,
    String? method,
    String? accuracy,
    String? distance,
  ) {
    final methodLabel = switch (method) {
      'assigned_location' => _t('Sucursal seleccionada sin GPS'),
      'geofence' => _t('Ubicación validada por GPS'),
      'not_checked' => _t('Sin validación GPS'),
      _ => _t('Information unavailable'),
    };
    final details = <String>[methodLabel];
    if (accuracy != null) details.add('${_t('Accuracy')}: $accuracy m');
    if (distance != null) details.add('${_t('Distance')}: $distance m');
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.my_location_outlined,
            size: 16,
            color: AppPalette.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${_t(label)}: ${details.join(' · ')}',
              style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreaks() {
    final breaks = (_summary?['breaks'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    if (breaks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          _t('No breaks recorded for this shift.'),
          style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        LocalizedText('Breaks', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        for (final breakData in breaks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Icon(
                  breakData['payment_classification'] == 'unpaid'
                      ? Icons.remove_circle_outline
                      : Icons.check_circle_outline,
                  size: 16,
                  color: breakData['payment_classification'] == 'unclassified'
                      ? AppPalette.warning
                      : AppPalette.tealDeep,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${breakData['work_date'] ?? ''} · '
                    '${breakData['segment_start_time'] ?? '—'}–'
                    '${breakData['segment_end_time'] ?? '—'} · '
                    '${breakData['payment_classification'] == 'unpaid'
                        ? _t('Unpaid')
                        : breakData['payment_classification'] == 'paid'
                        ? _t('Paid')
                        : _t('Unclassified')}'
                    '${breakData['minutes'] is num ? ' · ${(breakData['minutes'] as num).toStringAsFixed(0)} ${_t('minutes')}' : ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSegments() {
    final segments = (_summary?['segments'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final hasHoliday = segments.any(
      (segment) => segment['holiday_work_pay'] is Map,
    );
    if (segments.length <= 1 && !hasHoliday) {
      final note = segments.isEmpty
          ? null
          : segments.single['gross_estimate_note'];
      if (note is! String || !widget.canViewPay) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          _t(note),
          style: const TextStyle(color: AppPalette.warning, fontSize: 12),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (segments.length > 1) ...[
          const Divider(height: 20),
          LocalizedText(
            'Daily shift breakdown',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
        ],
        for (final segment in segments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (segments.length > 1)
                      Text(
                        '${segment['work_date'] ?? '—'} · '
                        '${segment['start_time'] ?? '—'}–${segment['end_time'] ?? '—'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    Text(
                      '${_t('Horas transcurridas')}: ${_hours(segment['elapsed_hours'])}',
                      style: const TextStyle(color: AppPalette.textMuted),
                    ),
                    if (segment['payable_hours'] is num)
                      Text(
                        '${_t('Horas pagables')}: ${_hours(segment['payable_hours'])}',
                        style: const TextStyle(color: AppPalette.textMuted),
                      ),
                    if (widget.canViewPay &&
                        segment['effective_hourly_rate'] is num)
                      Text(
                        '${_t(segment['compensation_type'] == 'annual_salary' ? 'Hourly-equivalent cost' : 'Hourly rate')}: ${_amount(segment['effective_hourly_rate'])}/h',
                        style: const TextStyle(color: AppPalette.textMuted),
                      ),
                    if (widget.canViewPay &&
                        segment['gross_estimate_amount'] is num)
                      Text(
                        '${_t('Gross estimate')}: ${_amount(segment['gross_estimate_amount'])}',
                        style: const TextStyle(
                          color: AppPalette.tealDeep,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                if (widget.canViewPay &&
                    segment['gross_estimate_note'] is String)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _t(segment['gross_estimate_note'] as String),
                      style: const TextStyle(
                        color: AppPalette.warning,
                        fontSize: 12,
                      ),
                    ),
                  ),
                _buildHolidayEstimate(segment),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHolidayEstimate(Map segment) {
    final holiday = segment['holiday_work_pay'];
    if (holiday is! Map) return const SizedBox.shrink();
    final reviewReasons = (holiday['review_reasons'] as List? ?? const [])
        .whereType<String>()
        .toList();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppPalette.warningSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_t('Statutory holiday')}: ${segment['holiday_name'] ?? _t('Holiday shift')}',
            style: const TextStyle(
              color: AppPalette.warning,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (holiday['statutory_holiday_pay_estimate'] is num)
            Text(
              '${_t('Holiday pay estimate')}: ${_amount(holiday['statutory_holiday_pay_estimate'])}',
            ),
          if (holiday['additional_work_premium_estimate'] is num)
            Text(
              '${_t('Work premium estimate')}: ${_amount(holiday['additional_work_premium_estimate'])}',
            ),
          for (final reason in reviewReasons) Text('• $reason'),
        ],
      ),
    );
  }

  Widget _buildDetails() {
    if (!widget.canLoadSummary) {
      return _InlineNotice(
        message: _t('Shift detail is not included in the current plan.'),
      );
    }
    if (_loading) return const LinearProgressIndicator();
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineNotice(message: _error!, isError: true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadSummary,
            icon: const Icon(Icons.refresh),
            label: Text(_t('Retry')),
          ),
        ],
      );
    }
    if (_summary == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _loadSummary,
          icon: const Icon(Icons.refresh),
          label: Text(_t('Load shift detail')),
        ),
      );
    }

    final status =
        _summary!['gross_estimate_status'] as String? ?? 'requires_review';
    final reasons = (_summary!['gross_estimate_reasons'] as List? ?? const [])
        .whereType<String>()
        .toList();
    final breakTrackingComplete = _summary!['break_tracking_complete'] == true;
    final unclassified =
        (_summary!['unclassified_break_count'] as num?)?.toInt() ?? 0;
    final grossStatusLabel = switch (status) {
      'estimated' => _t('Estimated'),
      'not_available' => _t('Not included'),
      _ => _t('Requires review'),
    };
    final grossStatusColor = status == 'estimated'
        ? AppPalette.success
        : status == 'not_available'
        ? AppPalette.textMuted
        : AppPalette.warning;
    final grossAmount = widget.canViewPay
        ? _amount(_summary!['gross_estimate_amount'])
        : _t('Not available');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unclassified > 0 || !breakTrackingComplete)
          _InlineNotice(
            message: _t(
              !breakTrackingComplete
                  ? 'Confirm break records before relying on hours or pay.'
                  : 'Classify all breaks before relying on payable hours or gross pay.',
            ),
            isWarning: true,
          ),
        if (unclassified > 0 || !breakTrackingComplete)
          const SizedBox(height: 12),
        Wrap(
          spacing: 24,
          runSpacing: 14,
          children: [
            _metric('Horas transcurridas', _hours(_summary!['elapsed_hours'])),
            if (_summary!['payable_hours'] is num)
              _metric('Horas pagables', _hours(_summary!['payable_hours'])),
            _metric(
              'Pausas no pagadas',
              '${((_summary!['unpaid_break_minutes'] as num?) ?? 0).toStringAsFixed(0)} ${_t('minutes')}',
            ),
            if (widget.canViewPay)
              _metric(
                'Gross estimate',
                grossAmount,
                emphasize: _summary!['gross_estimate_amount'] is num,
              ),
            if (widget.canViewPay && _summary!['effective_hourly_rate'] is num)
              _metric(
                _summary!['compensation_type'] == 'annual_salary'
                    ? 'Hourly-equivalent cost'
                    : 'Hourly rate',
                '${_amount(_summary!['effective_hourly_rate'])}/h',
              ),
            if (widget.canViewPay && _summary!['rate_varies'] == true)
              _metric('Hourly rate', _t('Rate changes during this shift.')),
            _metric(
              'Break tracking',
              breakTrackingComplete
                  ? _t('Break records complete')
                  : _t('Break records incomplete'),
            ),
          ],
        ),
        if (widget.canViewPay)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  status == 'estimated'
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_outlined,
                  size: 16,
                  color: grossStatusColor,
                ),
                Text(
                  grossStatusLabel,
                  style: TextStyle(
                    color: grossStatusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Text('·'),
                const LocalizedText(
                  'Gross base estimate; statutory holiday pay is shown separately.',
                  style: TextStyle(color: AppPalette.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        if (reasons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _InlineNotice(
              message: reasons.map(_t).join(' '),
              isWarning: true,
            ),
          ),
        if (!widget.canViewPay)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LocalizedText(
              'Pay details are only available to admins when gross estimates are included in the plan.',
              style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
            ),
          ),
        const SizedBox(height: 10),
        _methodLine(
          'Clock-in validation',
          widget.shift['clock_in_validation_method'] as String?,
          (widget.shift['clock_in_accuracy_meters'] as num?)?.toStringAsFixed(
            0,
          ),
          (widget.shift['clock_in_distance_meters'] as num?)?.toStringAsFixed(
            0,
          ),
        ),
        if (widget.shift['clocked_out_at_utc'] != null)
          _methodLine(
            'Clock-out validation',
            widget.shift['clock_out_validation_method'] as String?,
            (widget.shift['clock_out_accuracy_meters'] as num?)
                ?.toStringAsFixed(0),
            (widget.shift['clock_out_distance_meters'] as num?)
                ?.toStringAsFixed(0),
          ),
        _buildBreaks(),
        _buildSegments(),
        if (_summary!['clock_in_photo_available'] == true) ...[
          const Divider(height: 20),
          OutlinedButton.icon(
            onPressed: _loadingPhoto ? null : _viewClockInPhoto,
            icon: _loadingPhoto
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.photo_camera_back_outlined),
            label: Text(
              _loadingPhoto ? _t('Loading photo…') : _t('View clock-in photo'),
            ),
          ),
          if (_photoError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _InlineNotice(message: _photoError!, isError: true),
            ),
        ],
        const Divider(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _runAndReload(widget.onAdjust),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: Text(_t('Correct shift')),
            ),
            OutlinedButton.icon(
              onPressed: widget.onReviewBreaks,
              icon: const Icon(Icons.free_breakfast_outlined),
              label: Text(_t('Review breaks')),
            ),
            TextButton.icon(
              onPressed: widget.onShowHistory,
              icon: const Icon(Icons.history),
              label: Text(_t('View audit')),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = widget.shift['clocked_out_at_utc'] == null;
    final location =
        widget.shift['location_name'] as String? ?? _t('Unassigned / legacy');
    final timezone = widget.shift['timezone'] as String? ?? 'UTC';
    final knownGross = _summary?['gross_estimate_amount'];
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      visualDensity: VisualDensity.compact,
      onExpansionChanged: (expanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() => _expanded = expanded);
          if (expanded && _summary == null) _loadSummary();
        });
      },
      title: Text(
        _clockRange(),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppPalette.text,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.storefront_outlined,
              size: 14,
              color: AppPalette.textMuted,
            ),
            Text(
              location,
              style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
            ),
            Text(
              '· $timezone',
              style: const TextStyle(color: AppPalette.textMuted, fontSize: 12),
            ),
            if (knownGross is num && widget.canViewPay)
              Text(
                '${_t('Gross estimate')}: ${_amount(knownGross)}',
                style: const TextStyle(
                  color: AppPalette.tealDeep,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ShiftStatusPill(
            label: isOpen ? _t('Abierto') : _t('Cerrado'),
            open: isOpen,
          ),
          const SizedBox(width: 4),
          Icon(_expanded ? Icons.expand_less : Icons.expand_more),
        ],
      ),
      children: [
        Align(alignment: Alignment.centerLeft, child: _buildDetails()),
      ],
    );
  }
}

class _ShiftStatusPill extends StatelessWidget {
  const _ShiftStatusPill({required this.label, required this.open});

  final String label;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final color = open ? AppPalette.warning : AppPalette.success;
    final background = open ? AppPalette.warningSoft : AppPalette.successSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PayrollPage extends StatefulWidget {
  const _PayrollPage({
    required this.api,
    required this.locale,
    required this.reloadKey,
    required this.available,
    required this.onMessage,
  });

  final AdminApi api;
  final Locale locale;
  final int reloadKey;
  final bool available;
  final ValueChanged<String> onMessage;

  @override
  State<_PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<_PayrollPage> {
  final _anchorDate = TextEditingController();
  final _payDayOffset = TextEditingController(text: '5');
  final _scheduleReason = TextEditingController();
  String _frequency = 'monthly';
  DateTime _selectedDate = DateTime.now();
  Map<String, dynamic>? _schedule;
  Map<String, dynamic>? _navigation;
  Map<String, dynamic>? _run;
  List<Map<String, dynamic>> _lines = [];
  bool _loading = true;
  bool _working = false;
  String? _error;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void initState() {
    super.initState();
    if (widget.available) {
      _loadPayroll();
    } else {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant _PayrollPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.available && widget.available) {
      _loadPayroll();
    } else if (widget.reloadKey != oldWidget.reloadKey && widget.available) {
      _loadPayroll();
    }
  }

  @override
  void dispose() {
    _anchorDate.dispose();
    _payDayOffset.dispose();
    _scheduleReason.dispose();
    super.dispose();
  }

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _loadPayroll({String? onDate}) async {
    if (!mounted) return;
    if (!widget.available) {
      setState(() {
        _loading = false;
        _schedule = null;
        _navigation = null;
        _run = null;
        _lines = [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final schedule = await widget.api.payrollSchedule();
      if (schedule == null) {
        if (!mounted) return;
        setState(() {
          _schedule = null;
          _navigation = null;
          _run = null;
          _lines = [];
        });
        return;
      }
      final date =
          DateTime.tryParse(onDate ?? _dateString(_selectedDate)) ??
          _selectedDate;
      final navigation = await widget.api.payrollPeriod(_dateString(date));
      final period = Map<String, dynamic>.from(navigation['period'] as Map);
      final runs = await widget.api.payrollRuns(
        from: period['period_start'] as String,
        to: period['period_end'] as String,
      );
      final matchingRuns = runs.where(
        (run) =>
            run['period_start'] == period['period_start'] &&
            run['period_end'] == period['period_end'],
      );
      Map<String, dynamic>? details;
      if (matchingRuns.isNotEmpty && matchingRuns.first['id'] is num) {
        details = await widget.api.payrollRun(
          (matchingRuns.first['id'] as num).toInt(),
        );
      }
      if (!mounted) return;
      setState(() {
        _selectedDate = date;
        _schedule = schedule;
        _frequency = schedule['frequency'] as String? ?? 'monthly';
        _anchorDate.text = schedule['anchor_date'] as String? ?? '';
        _payDayOffset.text = '${schedule['pay_day_offset_days'] ?? 5}';
        _navigation = navigation;
        _run = details?['run'] is Map
            ? Map<String, dynamic>.from(details!['run'] as Map)
            : null;
        _lines = (details?['lines'] as List? ?? const [])
            .whereType<Map>()
            .map((line) => Map<String, dynamic>.from(line))
            .toList();
      });
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on TypeError {
      if (mounted) {
        setState(
          () => _error = _t('The server returned invalid payroll data.'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSchedule() async {
    final offset = int.tryParse(_payDayOffset.text.trim());
    if (offset == null || offset < 0 || offset > 31) {
      setState(() => _error = _t('Enter a pay date offset from 0 to 31 days.'));
      return;
    }
    final reason = _scheduleReason.text.trim();
    if (reason.length < 5 || reason.length > 500) {
      setState(
        () =>
            _error = _t('Provide a schedule change reason (5–500 characters).'),
      );
      return;
    }
    final anchor = _anchorDate.text.trim();
    if ((_frequency == 'weekly' || _frequency == 'biweekly') &&
        DateTime.tryParse(anchor) == null) {
      setState(() => _error = _t('Choose an anchor date for this pay period.'));
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await widget.api.savePayrollSchedule({
        'frequency': _frequency,
        'anchor_date': _frequency == 'weekly' || _frequency == 'biweekly'
            ? anchor
            : null,
        'pay_day_offset_days': offset,
        'reason': reason,
      });
      if (!mounted) return;
      _scheduleReason.clear();
      widget.onMessage(_t('Pay schedule saved.'));
      await _loadPayroll(onDate: _dateString(_selectedDate));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _changePeriod(String direction) async {
    final target = _navigation?[direction];
    if (target is! Map || target['period_start'] is! String) return;
    await _loadPayroll(onDate: target['period_start'] as String);
  }

  Future<void> _createRun() async {
    final period = _navigation?['period'];
    if (period is! Map || period['period_start'] is! String) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final response = await widget.api.createPayrollRun(
        period['period_start'] as String,
      );
      if (!mounted) return;
      setState(() {
        _run = Map<String, dynamic>.from(response['run'] as Map);
        _lines = (response['lines'] as List? ?? const [])
            .whereType<Map>()
            .map((line) => Map<String, dynamic>.from(line))
            .toList();
      });
      widget.onMessage(_t('Payroll draft created.'));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _refreshRun() async {
    final id = (_run?['id'] as num?)?.toInt();
    if (id == null) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final response = await widget.api.refreshPayrollRun(id);
      if (!mounted) return;
      setState(() {
        _run = Map<String, dynamic>.from(response['run'] as Map);
        _lines = (response['lines'] as List? ?? const [])
            .whereType<Map>()
            .map((line) => Map<String, dynamic>.from(line))
            .toList();
      });
      widget.onMessage(_t('Payroll draft refreshed.'));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _approveRun() async {
    final id = (_run?['id'] as num?)?.toInt();
    if (id == null) return;
    final reviewCount = (_run?['review_required_count'] as num?)?.toInt() ?? 0;
    final approval = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _PayrollApprovalDialog(
        locale: widget.locale,
        reviewCount: reviewCount,
      ),
    );
    if (approval == null) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await widget.api.approvePayrollRun(
        id,
        acceptReviewFlags: approval['accepted'] == true,
        reason: approval['reason'] as String?,
      );
      if (!mounted) return;
      widget.onMessage(_t('Payroll run approved.'));
      await _loadPayroll(onDate: _dateString(_selectedDate));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _lockRun() async {
    final id = (_run?['id'] as num?)?.toInt();
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Lock payroll run?')),
        content: Text(
          _t('Locking freezes this approved snapshot and enables CSV export.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('Lock run')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await widget.api.lockPayrollRun(id);
      if (!mounted) return;
      widget.onMessage(_t('Payroll run locked.'));
      await _loadPayroll(onDate: _dateString(_selectedDate));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _exportRun() async {
    final id = (_run?['id'] as num?)?.toInt();
    if (id == null) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final csv = await widget.api.exportPayrollRunCsv(id);
      final period = _navigation?['period'] as Map?;
      final start = period?['period_start'] as String? ?? 'payroll';
      final end = period?['period_end'] as String? ?? 'export';
      downloadPayrollCsv('payroll-$start-$end.csv', csv);
      widget.onMessage(_t('CSV export downloaded.'));
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on UnsupportedError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _frequencyLabel(String frequency) => switch (frequency) {
    'weekly' => _t('Weekly'),
    'biweekly' => _t('Every two weeks'),
    'semimonthly' => _t('Twice a month (1–15 and 16–end)'),
    _ => _t('Monthly'),
  };

  String _runStatusLabel(String status) => switch (status) {
    'approved' => _t('Approved'),
    'locked' => _t('Locked'),
    _ => _t('Draft'),
  };

  String _amount(dynamic value) =>
      value is num ? 'CAD ${value.toStringAsFixed(2)}' : _t('Unavailable');

  Widget _buildScheduleCard() {
    final weekly = _frequency == 'weekly' || _frequency == 'biweekly';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _t('Pay schedule'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                'Configure when each payroll period starts and the number of days until payday.',
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: DropdownButtonFormField<String>(
                    initialValue: _frequency,
                    decoration: InputDecoration(
                      labelText: _t('Pay frequency'),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final frequency in [
                        'weekly',
                        'biweekly',
                        'semimonthly',
                        'monthly',
                      ])
                        DropdownMenuItem(
                          value: frequency,
                          child: Text(_frequencyLabel(frequency)),
                        ),
                    ],
                    onChanged: _working
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _frequency = value);
                            }
                          },
                  ),
                ),
                if (weekly)
                  SizedBox(
                    width: 210,
                    child: _DatePickerField(
                      controller: _anchorDate,
                      label: 'First period start date',
                    ),
                  ),
                SizedBox(
                  width: 230,
                  child: TextField(
                    controller: _payDayOffset,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: _t('Days after period end until payday'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _scheduleReason,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: _t('Reason for schedule change (required)'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _working ? null : _saveSchedule,
                icon: const Icon(Icons.save_outlined),
                label: Text(_t('Save pay schedule')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodCard() {
    final period = _navigation?['period'] as Map?;
    if (period == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(_t('Save a pay schedule to create payroll periods.')),
        ),
      );
    }
    final previous = _navigation?['previous_period'] as Map?;
    final next = _navigation?['next_period'] as Map?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            IconButton(
              tooltip: _t('Previous period'),
              onPressed: _working || previous == null
                  ? null
                  : () => _changePeriod('previous_period'),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    '${period['period_start']} – ${period['period_end']}',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    '${_t('Pay date')}: ${period['pay_date']} · ${_frequencyLabel(period['frequency'] as String? ?? _frequency)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: _t('Next period'),
              onPressed: _working || next == null
                  ? null
                  : () => _changePeriod('next_period'),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRunCard() {
    if (_run == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('No payroll run for this period.'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _working ? null : _createRun,
                icon: const Icon(Icons.playlist_add),
                label: Text(_t('Create draft')),
              ),
            ],
          ),
        ),
      );
    }
    final status = _run!['status'] as String? ?? 'draft';
    final reviewCount = (_run!['review_required_count'] as num?)?.toInt() ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 10,
              children: [
                Text(
                  _t('Payroll review'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Chip(
                  avatar: Icon(
                    status == 'locked'
                        ? Icons.lock
                        : status == 'approved'
                        ? Icons.verified_outlined
                        : Icons.edit_note,
                    size: 18,
                  ),
                  label: Text(_runStatusLabel(status)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                Text(
                  '${_t('Estimated gross total')}: ${_amount(_run!['total_gross_estimate'])}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('${_t('Lines')}: ${_lines.length}'),
                Text('${_t('Requires review')}: $reviewCount'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                'Gross base estimate only. No overtime, deductions, tax withholding, or net pay is calculated.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              _t(
                'Statutory holiday estimates are shown separately and are excluded from the gross total.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status == 'draft')
                  OutlinedButton.icon(
                    onPressed: _working ? null : _refreshRun,
                    icon: const Icon(Icons.sync),
                    label: Text(_t('Refresh draft')),
                  ),
                if (status == 'draft')
                  FilledButton.icon(
                    onPressed: _working ? null : _approveRun,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: Text(_t('Review and approve')),
                  ),
                if (status == 'approved')
                  FilledButton.icon(
                    onPressed: _working ? null : _lockRun,
                    icon: const Icon(Icons.lock_outline),
                    label: Text(_t('Lock run')),
                  ),
                if (status == 'locked')
                  FilledButton.icon(
                    onPressed: _working ? null : _exportRun,
                    icon: const Icon(Icons.download_outlined),
                    label: Text(_t('Download Excel-compatible CSV')),
                  ),
              ],
            ),
            if (_lines.isEmpty) ...[
              const SizedBox(height: 18),
              Text(_t('No attendance lines were found for this period.')),
            ] else ...[
              const SizedBox(height: 18),
              for (final line in _lines) _buildPayrollLine(line),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPayrollLine(Map<String, dynamic> line) {
    final type = line['line_type'] as String? ?? '';
    final title = switch (type) {
      'salary_base' => _t('Salary period amount'),
      'attendance_detail' => _t('Salary attendance detail'),
      _ => _t('Hourly shift'),
    };
    final status = line['review_status'] as String? ?? 'requires_review';
    final statusText = switch (status) {
      'estimated' => _t('Estimated'),
      'informational' => _t('Informational'),
      _ => _t('Requires review'),
    };
    final snapshot = line['details'] is Map
        ? Map<String, dynamic>.from(line['details'] as Map)
        : const <String, dynamic>{};
    final details = <String>[
      if (line['work_date'] is String) line['work_date'] as String,
      if (line['location_name_snapshot'] is String)
        line['location_name_snapshot'] as String,
      if (line['start_time_local'] is String ||
          line['end_time_local'] is String)
        '${line['start_time_local'] ?? '–'} – ${line['end_time_local'] ?? '–'}',
      if (line['payable_hours'] is num)
        '${(line['payable_hours'] as num).toStringAsFixed(2)} ${_t('payable hours')}',
      if (line['elapsed_hours'] is num)
        '${(line['elapsed_hours'] as num).toStringAsFixed(2)} ${_t('elapsed hours')}',
      if (line['gross_rate'] is num && type != 'salary_base')
        '${_t(line['compensation_type'] == 'annual_salary' ? 'Hourly-equivalent cost' : 'Hourly rate')}: ${_amount(line['gross_rate'])} / h',
    ];
    final breakRows = (snapshot['breaks'] as List? ?? const [])
        .whereType<Map>()
        .map((breakRecord) {
          final start = breakRecord['segment_start_time'] as String? ?? '–';
          final end = breakRecord['segment_end_time'] as String? ?? '–';
          final classification = switch (breakRecord['payment_classification']
              as String?) {
            'paid' => _t('Paid'),
            'unpaid' => _t('Unpaid'),
            _ => _t('Unclassified'),
          };
          final minutes = breakRecord['minutes'];
          return '$start–$end · $classification'
              '${minutes is num ? ' · ${minutes.toStringAsFixed(0)} ${_t('minutes')}' : ''}';
        })
        .toList();
    final holidayPay = snapshot['holiday_work_pay'] is Map
        ? Map<String, dynamic>.from(snapshot['holiday_work_pay'] as Map)
        : null;
    return Card(
      color: AppPalette.canvas,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                Text(
                  '${line['employee_name_snapshot'] ?? _t('Employee')} · $title',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  _amount(line['gross_amount_estimate']),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (details.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(details.join(' · ')),
              ),
            const SizedBox(height: 5),
            Text(
              statusText,
              style: TextStyle(
                color: status == 'requires_review'
                    ? AppPalette.error
                    : AppPalette.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (line['review_reason'] is String &&
                (line['review_reason'] as String).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(line['review_reason'] as String),
              ),
            if (line['unpaid_break_minutes'] is num)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '${_t('Unpaid breaks')}: ${(line['unpaid_break_minutes'] as num).toStringAsFixed(0)} ${_t('minutes')}',
                ),
              ),
            for (final breakRow in breakRows)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('${_t('Break')}: $breakRow'),
              ),
            if (holidayPay != null) ...[
              const Divider(height: 18),
              Text(
                '${_t('Statutory holiday')}: ${snapshot['holiday_name'] ?? _t('Holiday shift')}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (holidayPay['statutory_holiday_pay_estimate'] is num)
                Text(
                  '${_t('Statutory holiday pay estimate')}: ${_amount(holidayPay['statutory_holiday_pay_estimate'])}',
                ),
              if (holidayPay['additional_work_premium_estimate'] is num)
                Text(
                  '${_t('Additional work premium estimate')}: ${_amount(holidayPay['additional_work_premium_estimate'])}',
                ),
              if (holidayPay['total_gross_for_shift_estimate'] is num)
                Text(
                  '${_t('Total holiday shift estimate')}: ${_amount(holidayPay['total_gross_for_shift_estimate'])}',
                ),
              for (final reason
                  in (holidayPay['review_reasons'] as List? ?? const [])
                      .whereType<String>())
                Text('• $reason'),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (!widget.available)
          _InlineNotice(
            message: _t(
              'Payroll period approval and export are not included in this plan.',
            ),
            isError: false,
          )
        else ...[
          if (_error != null) ...[
            _InlineNotice(message: _error!, isError: true),
            const SizedBox(height: 12),
          ],
          if (_working) const LinearProgressIndicator(),
          _buildScheduleCard(),
          const SizedBox(height: 12),
          if (_schedule != null) ...[
            _buildPeriodCard(),
            const SizedBox(height: 12),
            _buildRunCard(),
          ],
        ],
      ],
    );
  }
}

class _PayrollApprovalDialog extends StatefulWidget {
  const _PayrollApprovalDialog({
    required this.locale,
    required this.reviewCount,
  });

  final Locale locale;
  final int reviewCount;

  @override
  State<_PayrollApprovalDialog> createState() => _PayrollApprovalDialogState();
}

class _PayrollApprovalDialogState extends State<_PayrollApprovalDialog> {
  final _reason = TextEditingController();
  bool _accepted = false;
  String? _error;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _approve() {
    if (widget.reviewCount > 0 &&
        (!_accepted || _reason.text.trim().length < 5)) {
      setState(
        () => _error = _t(
          'Acknowledge the review flags and provide a reason (at least 5 characters).',
        ),
      );
      return;
    }
    Navigator.pop(context, {
      'accepted': _accepted,
      'reason': _reason.text.trim().isEmpty ? null : _reason.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasFlags = widget.reviewCount > 0;
    return AlertDialog(
      title: Text(_t('Review and approve payroll')),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasFlags
                  ? '${_t('This run has')} ${widget.reviewCount} ${_t('items requiring review. Verify them before approval.')}'
                  : _t('Verify the time and gross estimates before approval.'),
            ),
            if (hasFlags)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _accepted,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(_t('I reviewed and acknowledge these flags.')),
                onChanged: (value) => setState(() => _accepted = value == true),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _reason,
              maxLength: 500,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: hasFlags
                    ? _t('Approval reason (required)')
                    : _t('Approval note (optional)'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppPalette.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(onPressed: _approve, child: Text(_t('Approve run'))),
      ],
    );
  }
}
