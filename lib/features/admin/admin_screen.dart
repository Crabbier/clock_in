import 'dart:async';

import '../../l10n/ui_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/admin_api.dart';
import '../../location/address_geocoding_service.dart';
import '../../l10n/language_picker.dart';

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
  int _selectedPage = 0;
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
      final results = await Future.wait([
        widget.api.locations(),
        widget.api.employees(),
        widget.api.shifts(
          locationId: _shiftLocationFilter,
          status: _shiftStatus,
        ),
        widget.api.leaveRequests(status: _leaveStatus),
      ]);
      if (!mounted) return;
      setState(() {
        _locations = results[0];
        _employees = results[1];
        _shifts = results[2];
        _leaveRequests = results[3];
      });
    } on AdminApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
      builder: (context) => _LocationEditor(location: location),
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
              style: const TextStyle(color: Color(0xFF687A73)),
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
                side: const BorderSide(color: Color(0xFFE0E9E5)),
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
                        style: TextStyle(color: Color(0xFF687A73)),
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
              NavigationRail(
                extended: width >= 1100,
                selectedIndex: _selectedPage,
                onDestinationSelected: (index) {
                  setState(() => _selectedPage = index);
                  if (index >= 2) _refresh();
                },
                leading: const Padding(
                  padding: EdgeInsets.fromLTRB(12, 16, 12, 28),
                  child: _AdminBrand(compact: true),
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.badge_outlined),
                    selectedIcon: Icon(Icons.badge),
                    label: LocalizedText('Empleados'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.store_outlined),
                    selectedIcon: Icon(Icons.store),
                    label: LocalizedText('Sucursales'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.schedule_outlined),
                    selectedIcon: Icon(Icons.schedule),
                    label: LocalizedText('Turnos'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.event_available_outlined),
                    selectedIcon: Icon(Icons.event_available),
                    label: LocalizedText('Ausencias'),
                  ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: _InlineNotice(message: _error!, isError: true),
                    ),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: _refresh,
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
          : NavigationBar(
              selectedIndex: _selectedPage,
              onDestinationSelected: (index) {
                setState(() => _selectedPage = index);
                if (index >= 2) _refresh();
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.badge_outlined),
                  selectedIcon: Icon(Icons.badge),
                  label: 'Empleados',
                ),
                NavigationDestination(
                  icon: Icon(Icons.store_outlined),
                  selectedIcon: Icon(Icons.store),
                  label: 'Sucursales',
                ),
                NavigationDestination(
                  icon: Icon(Icons.schedule_outlined),
                  selectedIcon: Icon(Icons.schedule),
                  label: 'Turnos',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_available_outlined),
                  selectedIcon: Icon(Icons.event_available),
                  label: 'Ausencias',
                ),
              ],
            ),
    );
  }

  Widget _buildTopBar() {
    final title = switch (_selectedPage) {
      0 => 'Empleados',
      1 => 'Sucursales',
      2 => 'Turnos',
      _ => 'Ausencias',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF193A33),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                LocalizedText(
                  '${_user?['email']} · ${translateUiText(_isAdmin ? 'Administrador' : 'Manager', widget.locale)}',
                  style: const TextStyle(color: Color(0xFF687A73)),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: translateUiText(
              'Actualizar',
              Localizations.localeOf(context),
            ),
            onPressed: _isLoading ? null : _refresh,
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
      ),
    );
  }

  Widget _buildSelectedPage() {
    return switch (_selectedPage) {
      0 => _buildEmployeesPage(),
      1 => _buildLocationsPage(),
      2 => _buildShiftsPage(),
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
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: active
                ? const Color(0xFFDCEFE8)
                : const Color(0xFFE9ECEA),
            child: LocalizedText(
              (employee['full_name'] as String? ?? '?')
                  .trim()
                  .characters
                  .first
                  .toUpperCase(),
              style: const TextStyle(
                color: Color(0xFF176B58),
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
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront_outlined, color: Color(0xFF176B58)),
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
              style: const TextStyle(color: Color(0xFF687A73)),
            ),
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

  Widget _buildShiftsPage() {
    final shiftsByEmployee = <String, List<Map<String, dynamic>>>{};
    for (final shift in _shifts) {
      final employeeName = shift['employee_name'] as String? ?? '';
      final employeeId = shift['employee_id'];
      final key = employeeId == null ? 'name:$employeeName' : 'id:$employeeId';
      shiftsByEmployee.putIfAbsent(key, () => []).add(shift);
    }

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
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 230,
              child: DropdownButtonFormField<int?>(
                initialValue: _shiftLocationFilter,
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

  Widget _employeeShiftsCard(
    String employeeKey,
    List<Map<String, dynamic>> shifts,
  ) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3EBE7)),
      ),
      child: ExpansionTile(
        key: PageStorageKey<String>(employeeKey),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        visualDensity: VisualDensity.compact,
        title: LocalizedText(
          shifts.first['employee_name'] as String? ?? '',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
    final clockInValue = shift['clocked_in_at_local'] as String? ?? '—';
    final clockIn = _compactShiftTime(clockInValue);
    final clockOutValue = shift['clocked_out_at_local'] as String?;
    final crossesDate =
        clockOutValue != null &&
        clockInValue.split(' ').first != clockOutValue.split(' ').first;
    final clockOut = clockOutValue == null
        ? translateUiText('En curso', Localizations.localeOf(context))
        : _compactShiftTime(clockOutValue, includeDate: crossesDate);
    final location = shift['location_name'] as String? ?? '';

    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      title: Text(
        '$clockIn → $clockOut',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: location.isEmpty
          ? null
          : LocalizedText(
              location,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF687A73)),
            ),
      trailing: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        tooltip: translateUiText(
          'Acciones del turno',
          Localizations.localeOf(context),
        ),
        onSelected: (action) {
          if (action == 'adjust') _adjustShift(shift);
          if (action == 'history') _showAdjustments(shift);
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'adjust',
            child: ListTile(
              leading: Icon(Icons.edit_calendar_outlined),
              title: LocalizedText('Corregir turno'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: 'history',
            child: ListTile(
              leading: Icon(Icons.history),
              title: LocalizedText('Ver auditoría'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  String _compactShiftTime(String value, {bool includeDate = true}) {
    final parts = value.split(' ');
    if (parts.length < 2) return value;
    return includeDate ? '${parts[0]} ${parts[1]}' : parts[1];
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
              style: const TextStyle(color: Color(0xFF687A73)),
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
                style: const TextStyle(color: Color(0xFF35564C)),
              ),
            ],
            if ((request['decision_note'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              LocalizedText(
                'Respuesta: ${request['decision_note']}',
                style: const TextStyle(color: Color(0xFF687A73)),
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
                style: const TextStyle(color: Color(0xFF687A73)),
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
  const _AdminBrand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFDCEFE8),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(Icons.schedule, color: Color(0xFF176B58)),
        ),
        if (!compact) ...[
          const SizedBox(width: 12),
          const LocalizedText(
            'PUNCH',
            style: TextStyle(
              color: Color(0xFF123B34),
              letterSpacing: 2,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    );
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
  const _InlineNotice({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final foreground = isError
        ? const Color(0xFF8A352C)
        : const Color(0xFF176B58);
    final background = isError
        ? const Color(0xFFFFECE9)
        : const Color(0xFFE7F4EE);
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
          side: const BorderSide(color: Color(0xFFE3EBE7)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF176B58)),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LocalizedText(
                    value,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  LocalizedText(
                    label,
                    style: const TextStyle(color: Color(0xFF687A73)),
                  ),
                ],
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
        border: Border.all(color: const Color(0xFFE3EBE7)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: const Color(0xFF176B58)),
          const SizedBox(height: 12),
          LocalizedText(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF687A73)),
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
    final color = active ? const Color(0xFF176B58) : const Color(0xFF697771);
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
          style: const TextStyle(color: Color(0xFF687A73), fontSize: 12),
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
              style: TextStyle(color: Color(0xFF687A73)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              LocalizedText(
                _error!,
                style: const TextStyle(color: Color(0xFF9A3E32)),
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
                style: const TextStyle(color: Color(0xFF687A73), fontSize: 12),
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
                style: TextStyle(color: Color(0xFF687A73), fontSize: 12),
              ),
              const SizedBox(height: 8),
              ...List.generate(7, (index) {
                final weekday = index + 1;
                final enabled = _enabledWeekdays.contains(weekday);
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 6),
                  color: const Color(0xFFF7F9F8),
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
                  style: const TextStyle(color: Color(0xFF9A3E32)),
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
          child: const LocalizedText('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const LocalizedText('Guardar')),
      ],
    );
  }
}

class _LocationEditor extends StatefulWidget {
  const _LocationEditor({this.location});

  final Map<String, dynamic>? location;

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
                    style: const TextStyle(color: Color(0xFF687A73)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: LocalizedText(
                  'Geocerca: radio de ${_radiusMeters.toStringAsFixed(0)} m · '
                  'precisión máxima de ${_maxAccuracyMeters.toStringAsFixed(0)} m',
                  style: const TextStyle(color: Color(0xFF687A73)),
                ),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: LocalizedText(
                  'Búsqueda de direcciones con OpenStreetMap.',
                  style: TextStyle(color: Color(0xFF687A73), fontSize: 12),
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
                style: const TextStyle(color: Color(0xFF687A73), fontSize: 12),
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
                  style: const TextStyle(color: Color(0xFF9A3E32)),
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
