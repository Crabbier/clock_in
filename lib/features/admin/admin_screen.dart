import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/admin_api.dart';
import '../../location/address_geocoding_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({required this.api, super.key});

  final AdminApi api;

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
      ..showSnackBar(SnackBar(content: Text(message)));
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
          title: const Text('Historial de correcciones'),
          content: SizedBox(
            width: 520,
            child: changes.isEmpty
                ? const Text('Este turno todavía no tiene correcciones.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: changes.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final change = changes[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(change['reason'] as String? ?? ''),
                        subtitle: Text(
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
              child: const Text('Cerrar'),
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
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(description),
            const SizedBox(height: 18),
            Text(label, style: const TextStyle(color: Color(0xFF687A73))),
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
            label: const Text('Copiar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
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
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(confirmLabel),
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
                      const SizedBox(height: 28),
                      Text(
                        'Panel de administración',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Inicia sesión con tu cuenta de trabajo.',
                        style: TextStyle(color: Color(0xFF687A73)),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        decoration: const InputDecoration(
                          labelText: 'Correo electrónico',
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
                        decoration: const InputDecoration(
                          labelText: 'Contraseña',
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
                            : const Text('Iniciar sesión'),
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
                    label: Text('Empleados'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.store_outlined),
                    selectedIcon: Icon(Icons.store),
                    label: Text('Sucursales'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.schedule_outlined),
                    selectedIcon: Icon(Icons.schedule),
                    label: Text('Turnos'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.event_available_outlined),
                    selectedIcon: Icon(Icons.event_available),
                    label: Text('Ausencias'),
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
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF193A33),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${_user?['email']} · ${_isAdmin ? 'Administrador' : 'Manager'}',
                  style: const TextStyle(color: Color(0xFF687A73)),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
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
            label: const Text('Añadir empleado'),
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
            child: Text(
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
          title: Text(
            employee['full_name'] as String? ?? '',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '$locations\n${active ? 'Activo' : 'Inactivo'}'
            '${employee['has_open_shift'] == true ? ' · Turno abierto' : ''}\n'
            '${hasPortalAccount ? 'Portal: ${portalEmail ?? 'Activo'}' : 'Sin acceso al portal'}',
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            tooltip: 'Acciones',
            onSelected: (action) {
              if (action == 'pin') _resetPin(employee);
              if (action == 'status' && _isAdmin) _toggleEmployee(employee);
              if (action == 'locations') _editEmployeeLocations(employee);
              if (action == 'portal' && _isAdmin) {
                _manageEmployeePortalAccess(employee);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'locations',
                child: ListTile(
                  leading: Icon(Icons.store_mall_directory_outlined),
                  title: Text('Editar sucursales'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'pin',
                child: ListTile(
                  leading: Icon(Icons.password),
                  title: Text('Restablecer código'),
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
                    title: Text(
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
                    title: Text(active ? 'Desactivar' : 'Activar'),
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
                  label: const Text('Añadir sucursal'),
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
                  child: Text(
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
                    tooltip: 'Editar sucursal',
                    onPressed: () => _createOrEditLocation(location: location),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(location['address'] as String? ?? ''),
            const SizedBox(height: 8),
            Text(
              'Radio ${location['radius_meters']} m · precisión máx. '
              '${location['max_accuracy_meters']} m · '
              '${location['timezone']}',
              style: const TextStyle(color: Color(0xFF687A73)),
            ),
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
        _buildSectionHeader(
          'Registro de turnos',
          'Las horas se muestran en la zona horaria de cada sucursal.',
          action: OutlinedButton.icon(
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar'),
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
                decoration: const InputDecoration(
                  labelText: 'Todas las sucursales',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Todas las sucursales'),
                  ),
                  ..._locations.map(
                    (location) => DropdownMenuItem<int?>(
                      value: location['id'] as int,
                      child: Text(location['name'] as String),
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
                decoration: const InputDecoration(
                  labelText: 'Estado',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Todos')),
                  DropdownMenuItem(value: 'open', child: Text('Abiertos')),
                  DropdownMenuItem(value: 'closed', child: Text('Cerrados')),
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
          ..._shifts.map(_shiftCard),
      ],
    );
  }

  Widget _shiftCard(Map<String, dynamic> shift) {
    final isOpen = shift['clocked_out_at_utc'] == null;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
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
                Expanded(
                  child: Text(
                    shift['employee_name'] as String? ?? '',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusPill(
                  label: isOpen ? 'Abierto' : 'Cerrado',
                  active: isOpen,
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Acciones del turno',
                  onSelected: (action) {
                    if (action == 'adjust') _adjustShift(shift);
                    if (action == 'history') _showAdjustments(shift);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'adjust',
                      child: ListTile(
                        leading: Icon(Icons.edit_calendar_outlined),
                        title: Text('Corregir turno'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'history',
                      child: ListTile(
                        leading: Icon(Icons.history),
                        title: Text('Ver auditoría'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${shift['location_name']} · ${shift['timezone']}',
              style: const TextStyle(color: Color(0xFF687A73)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _ShiftTime(
                  label: 'Entrada',
                  value: shift['clocked_in_at_local'] as String? ?? '—',
                ),
                _ShiftTime(
                  label: 'Salida',
                  value: shift['clocked_out_at_local'] as String? ?? 'En curso',
                ),
                _ShiftTime(label: 'Horas', value: '${shift['hours_worked']} h'),
              ],
            ),
          ],
        ),
      ),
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
            decoration: const InputDecoration(
              labelText: 'Estado de solicitud',
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(value: 'pending', child: Text('Pendientes')),
              DropdownMenuItem(value: 'approved', child: Text('Aprobadas')),
              DropdownMenuItem(value: 'rejected', child: Text('Rechazadas')),
              DropdownMenuItem(value: 'all', child: Text('Todas')),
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
                  child: Text(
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
            Text(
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
              Text(
                'Nota: ${request['reason']}',
                style: const TextStyle(color: Color(0xFF35564C)),
              ),
            ],
            if ((request['decision_note'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(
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
                    label: const Text('Aprobar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _reviewLeaveRequest(request, 'rejected'),
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar'),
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
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Color(0xFF687A73))),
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
          const Text(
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
          child: Text(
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
      child: Text(message, style: TextStyle(color: foreground)),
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
                  Text(value, style: Theme.of(context).textTheme.titleLarge),
                  Text(label, style: const TextStyle(color: Color(0xFF687A73))),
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
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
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
      child: Text(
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
        Text(
          label,
          style: const TextStyle(color: Color(0xFF687A73), fontSize: 12),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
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
      title: const Text('Crear acceso al portal'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se configurará una cuenta personal para ${widget.employeeName}.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Correo del empleado',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 10),
            const Text(
              'Se generará una contraseña temporal de un solo uso. El empleado tendrá que cambiarla al entrar.',
              style: TextStyle(color: Color(0xFF687A73)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFF9A3E32))),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Crear acceso')),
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
      title: Text(approved ? 'Aprobar solicitud' : 'Rechazar solicitud'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              approved
                  ? 'Confirma que deseas aprobar esta ausencia.'
                  : 'Confirma que deseas rechazar esta ausencia.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Nota para el empleado (opcional)',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          child: Text(approved ? 'Aprobar' : 'Rechazar'),
        ),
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
      title: const Text('Añadir empleado'),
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
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Sucursales asignadas',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              ...widget.locations.map((location) {
                final id = location['id'] as int;
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _selected.contains(id),
                  title: Text(location['name'] as String),
                  subtitle: Text(location['address'] as String),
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
                Text(_error!, style: const TextStyle(color: Color(0xFF9A3E32))),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Crear empleado')),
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
      title: const Text('Sucursales asignadas'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ...widget.locations.map((location) {
                final id = location['id'] as int;
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _selected.contains(id),
                  title: Text(location['name'] as String),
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
                  child: Text(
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
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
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
  late final TextEditingController _timezone;
  late final AddressGeocodingService _geocodingService;
  late final double _radiusMeters;
  late final double _maxAccuracyMeters;
  double? _latitude;
  double? _longitude;
  String? _resolvedAddress;
  bool _isActive = true;
  bool _isGeocoding = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final location = widget.location ?? const <String, dynamic>{};
    _name = TextEditingController(text: location['name'] as String? ?? '');
    _address = TextEditingController(
      text: location['address'] as String? ?? '',
    );
    _latitude = (location['latitude'] as num?)?.toDouble();
    _longitude = (location['longitude'] as num?)?.toDouble();
    if (_latitude != null && _longitude != null) {
      _resolvedAddress = _address.text.trim();
    }
    _address.addListener(_onAddressChanged);
    _radiusMeters =
        (location['radius_meters'] as num?)?.toDouble() ?? _defaultRadiusMeters;
    _maxAccuracyMeters =
        (location['max_accuracy_meters'] as num?)?.toDouble() ??
        _defaultMaxAccuracyMeters;
    _geocodingService = AddressGeocodingService();
    _timezone = TextEditingController(
      text: location['timezone'] as String? ?? 'America/Toronto',
    );
    _isActive = location['is_active'] as bool? ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _timezone.dispose();
    _geocodingService.dispose();
    super.dispose();
  }

  void _onAddressChanged() {
    if (_resolvedAddress == null || _address.text.trim() == _resolvedAddress) {
      return;
    }
    setState(() {
      _latitude = null;
      _longitude = null;
      _resolvedAddress = null;
      _error = null;
    });
  }

  Future<void> _findCoordinates() async {
    final address = _address.text.trim();
    if (address.isEmpty) {
      setState(() => _error = 'Escribe la dirección de la sucursal.');
      return;
    }

    setState(() {
      _isGeocoding = true;
      _error = null;
    });
    try {
      final result = await _geocodingService.findCoordinates(address);
      if (!mounted) return;
      if (_address.text.trim() != address) {
        setState(
          () => _error =
              'La dirección cambió durante la búsqueda. Vuelve a buscarla.',
        );
        return;
      }
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
        _resolvedAddress = address;
      });
    } on AddressGeocodingException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  void _save() {
    final address = _address.text.trim();
    if (_name.text.trim().isEmpty || _address.text.trim().isEmpty) {
      setState(() => _error = 'Completa el nombre y la dirección.');
      return;
    }
    if (_latitude == null ||
        _longitude == null ||
        _resolvedAddress != address) {
      setState(
        () => _error = 'Busca la dirección para obtener sus coordenadas.',
      );
      return;
    }
    Navigator.pop(context, {
      'name': _name.text.trim(),
      'address': address,
      'latitude': _latitude,
      'longitude': _longitude,
      'radius_meters': _radiusMeters,
      'max_accuracy_meters': _maxAccuracyMeters,
      'timezone': _timezone.text.trim(),
      if (widget.location != null) 'is_active': _isActive,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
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
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _address,
                decoration: const InputDecoration(
                  labelText: 'Dirección',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _isGeocoding ? null : _findCoordinates,
                  icon: _isGeocoding
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.location_searching),
                  label: Text(
                    _isGeocoding
                        ? 'Buscando dirección...'
                        : 'Obtener coordenadas',
                  ),
                ),
              ),
              if (_latitude != null && _longitude != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Coordenadas: ${_latitude!.toStringAsFixed(6)}, '
                    '${_longitude!.toStringAsFixed(6)}',
                    style: const TextStyle(color: Color(0xFF687A73)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Geocerca: radio de ${_radiusMeters.toStringAsFixed(0)} m · '
                  'precisión máxima de ${_maxAccuracyMeters.toStringAsFixed(0)} m',
                  style: const TextStyle(color: Color(0xFF687A73)),
                ),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Búsqueda de direcciones con OpenStreetMap.',
                  style: TextStyle(color: Color(0xFF687A73), fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _timezone,
                decoration: const InputDecoration(
                  labelText: 'Zona horaria',
                  hintText: 'America/Toronto',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.location != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isActive,
                  title: const Text('Sucursal activa'),
                  onChanged: (value) => setState(() => _isActive = value),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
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
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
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
  late final TextEditingController _clockIn;
  late final TextEditingController _clockOut;
  final _reason = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _clockIn = TextEditingController(
      text: widget.shift['clocked_in_at_edit'] as String? ?? '',
    );
    _clockOut = TextEditingController(
      text: widget.shift['clocked_out_at_edit'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    _clockIn.dispose();
    _clockOut.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final clockIn = _clockIn.text.trim();
    final clockOut = _clockOut.text.trim();
    if (!RegExp(
      r'(Z|[+-]\d{2}:\d{2})$',
      caseSensitive: false,
    ).hasMatch(clockIn)) {
      setState(
        () => _error =
            'La entrada debe incluir zona horaria, por ejemplo -05:00.',
      );
      return;
    }
    if (clockOut.isNotEmpty &&
        !RegExp(
          r'(Z|[+-]\d{2}:\d{2})$',
          caseSensitive: false,
        ).hasMatch(clockOut)) {
      setState(
        () =>
            _error = 'La salida debe incluir zona horaria, por ejemplo -05:00.',
      );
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
        clockedOutAt: clockOut.isEmpty ? null : clockOut,
        reason: _reason.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Corregir turno'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.shift['employee_name']} · ${widget.shift['location_name']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _clockIn,
                decoration: const InputDecoration(
                  labelText: 'Entrada (ISO 8601 con offset)',
                  hintText: '2026-11-15T09:00:00-05:00',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _clockOut,
                decoration: const InputDecoration(
                  labelText: 'Salida; vacío para dejar turno abierto',
                  hintText: '2026-11-15T17:00:00-05:00',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo obligatorio',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Color(0xFF9A3E32))),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar corrección')),
      ],
    );
  }
}
