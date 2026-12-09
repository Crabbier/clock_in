import 'package:flutter/material.dart';

const Map<String, Map<String, String>> _translations = {
  'Panel de administración': {
    'en': 'Administration',
    'fr': 'Administration',
    'es': 'Panel de administración',
  },
  'Developer console': {
    'en': 'Developer console',
    'fr': 'Console développeur',
    'es': 'Panel de desarrollador',
  },
  'Internal access only': {
    'en': 'Internal access only',
    'fr': 'Accès interne uniquement',
    'es': 'Acceso interno únicamente',
  },
  'Sign in with a developer account. Customer accounts cannot access this console.': {
    'en':
        'Sign in with a developer account. Customer accounts cannot access this console.',
    'fr':
        'Connectez-vous avec un compte développeur. Les comptes clients ne peuvent pas accéder à cette console.',
    'es':
        'Inicia sesión con una cuenta de desarrollador. Las cuentas de clientes no pueden acceder a este panel.',
  },
  'Customers': {'en': 'Customers', 'fr': 'Clients', 'es': 'Clientes'},
  'More options': {
    'en': 'More options',
    'fr': 'Plus d’options',
    'es': 'Más opciones',
  },
  'Plans': {'en': 'Plans', 'fr': 'Forfaits', 'es': 'Planes'},
  'Manage organizations, Owners, subscription plans, and manual billing dates.': {
    'en':
        'Manage organizations, Owners, subscription plans, and manual billing dates.',
    'fr':
        'Gérez les organisations, les propriétaires, les forfaits et les dates de facturation manuelle.',
    'es':
        'Administra organizaciones, Owners, planes y fechas de cobro manuales.',
  },
  'Add organization': {
    'en': 'Add organization',
    'fr': 'Ajouter une organisation',
    'es': 'Añadir organización',
  },
  'Organizations': {
    'en': 'Organizations',
    'fr': 'Organisations',
    'es': 'Organizaciones',
  },
  'Active subscriptions': {
    'en': 'Active subscriptions',
    'fr': 'Abonnements actifs',
    'es': 'Suscripciones activas',
  },
  'Due in 30 days': {
    'en': 'Due in 30 days',
    'fr': 'Échéance dans 30 jours',
    'es': 'Vencen en 30 días',
  },
  'Organization created and Owner invitation email sent.': {
    'en': 'Organization created and Owner invitation email sent.',
    'fr': 'Organisation créée et invitation envoyée au propriétaire.',
    'es': 'Organización creada y se envió la invitación al Owner.',
  },
  'Organization created, but the hosting mail service did not accept the invitation. Use Resend invitation to try again.': {
    'en':
        'Organization created, but the hosting mail service did not accept the invitation. Use Resend invitation to try again.',
    'fr':
        'Organisation créée, mais le service de courriel de l’hébergement a refusé l’invitation. Réessayez avec Renvoyer l’invitation.',
    'es':
        'La organización se creó, pero el servicio de correo del hosting no aceptó la invitación. Usa Reenviar invitación para intentarlo otra vez.',
  },
  'Subscription updated.': {
    'en': 'Subscription updated.',
    'fr': 'Abonnement mis à jour.',
    'es': 'Suscripción actualizada.',
  },
  'Owner invitation email sent.': {
    'en': 'Owner invitation email sent.',
    'fr': 'Invitation envoyée au propriétaire.',
    'es': 'Se envió la invitación al Owner.',
  },
  'The hosting mail service did not accept the invitation.': {
    'en': 'The hosting mail service did not accept the invitation.',
    'fr': 'Le service de courriel de l’hébergement a refusé l’invitation.',
    'es': 'El servicio de correo del hosting no aceptó la invitación.',
  },
  'Plan created.': {
    'en': 'Plan created.',
    'fr': 'Forfait créé.',
    'es': 'Plan creado.',
  },
  'Plan updated.': {
    'en': 'Plan updated.',
    'fr': 'Forfait mis à jour.',
    'es': 'Plan actualizado.',
  },
  'Create a plan before onboarding a customer.': {
    'en': 'Create a plan before onboarding a customer.',
    'fr': 'Créez un forfait avant d’inscrire un client.',
    'es': 'Crea un plan antes de registrar un cliente.',
  },
  'No organizations yet': {
    'en': 'No organizations yet',
    'fr': 'Aucune organisation pour le moment',
    'es': 'Aún no hay organizaciones',
  },
  'Add an organization to start onboarding customers.': {
    'en': 'Add an organization to start onboarding customers.',
    'fr': 'Ajoutez une organisation pour commencer l’inscription des clients.',
    'es': 'Añade una organización para comenzar a registrar clientes.',
  },
  'No plans yet': {
    'en': 'No plans yet',
    'fr': 'Aucun forfait pour le moment',
    'es': 'Aún no hay planes',
  },
  'Add plans and define the location, active-employee, and monthly price limits.': {
    'en':
        'Add plans and define the location, active-employee, and monthly price limits.',
    'fr':
        'Ajoutez des forfaits et définissez les limites d’établissements, d’employés actifs et le prix mensuel.',
    'es':
        'Añade planes y define límites de sucursales, empleados activos y precio mensual.',
  },
  'Add plans, set usage limits, and choose included features.': {
    'en': 'Add plans, set usage limits, and choose included features.',
    'fr':
        'Ajoutez des forfaits, définissez les limites et choisissez les fonctionnalités incluses.',
    'es':
        'Añade planes, establece límites de uso y elige las funciones incluidas.',
  },
  'Add plan': {
    'en': 'Add plan',
    'fr': 'Ajouter un forfait',
    'es': 'Añadir plan',
  },
  'Plan created': {
    'en': 'Plan created',
    'fr': 'Forfait créé',
    'es': 'Plan creado',
  },
  'Plan updated': {
    'en': 'Plan updated',
    'fr': 'Forfait mis à jour',
    'es': 'Plan actualizado',
  },
  'Edit plan': {
    'en': 'Edit plan',
    'fr': 'Modifier le forfait',
    'es': 'Editar plan',
  },
  'Plan code': {
    'en': 'Plan code',
    'fr': 'Code du forfait',
    'es': 'Código del plan',
  },
  'Lowercase identifier; cannot be changed later.': {
    'en': 'Lowercase identifier; cannot be changed later.',
    'fr': 'Identifiant en minuscules; il ne pourra pas être modifié.',
    'es': 'Identificador en minúsculas; no se podrá cambiar después.',
  },
  'Use 2-64 lowercase letters, numbers, or hyphens.': {
    'en': 'Use 2-64 lowercase letters, numbers, or hyphens.',
    'fr': 'Utilisez 2 à 64 lettres minuscules, chiffres ou traits d’union.',
    'es': 'Usa de 2 a 64 letras minúsculas, números o guiones.',
  },
  'Plan name': {
    'en': 'Plan name',
    'fr': 'Nom du forfait',
    'es': 'Nombre del plan',
  },
  'Maximum locations': {
    'en': 'Maximum locations',
    'fr': 'Nombre maximal d’établissements',
    'es': 'Máximo de sucursales',
  },
  'Maximum active employees': {
    'en': 'Maximum active employees',
    'fr': 'Nombre maximal d’employés actifs',
    'es': 'Máximo de empleados activos',
  },
  'Leave empty for unlimited.': {
    'en': 'Leave empty for unlimited.',
    'fr': 'Laissez vide pour une limite illimitée.',
    'es': 'Déjalo vacío para que sea ilimitado.',
  },
  'Monthly price': {
    'en': 'Monthly price',
    'fr': 'Prix mensuel',
    'es': 'Precio mensual',
  },
  'Price not set': {
    'en': 'Price not set',
    'fr': 'Prix non défini',
    'es': 'Precio sin definir',
  },
  'Currency': {'en': 'Currency', 'fr': 'Devise', 'es': 'Moneda'},
  'Use a 3-letter currency code.': {
    'en': 'Use a 3-letter currency code.',
    'fr': 'Utilisez un code de devise de 3 lettres.',
    'es': 'Usa un código de moneda de 3 letras.',
  },
  'Enter a valid non-negative price.': {
    'en': 'Enter a valid non-negative price.',
    'fr': 'Entrez un prix valide positif ou nul.',
    'es': 'Introduce un precio válido mayor o igual a cero.',
  },
  'Enter a positive whole number or leave empty.': {
    'en': 'Enter a positive whole number or leave empty.',
    'fr': 'Entrez un entier positif ou laissez vide.',
    'es': 'Introduce un número entero positivo o déjalo vacío.',
  },
  'Enter valid limits and price.': {
    'en': 'Enter valid limits and price.',
    'fr': 'Entrez des limites et un prix valides.',
    'es': 'Introduce límites y precio válidos.',
  },
  'Save plan': {'en': 'Save plan', 'fr': 'Enregistrer', 'es': 'Guardar plan'},
  'Plan active': {
    'en': 'Plan active',
    'fr': 'Forfait actif',
    'es': 'Plan activo',
  },
  'Plan features': {
    'en': 'Plan features',
    'fr': 'Fonctionnalités du forfait',
    'es': 'Funciones del plan',
  },
  'GPS location verification': {
    'en': 'GPS location verification',
    'fr': 'Validation de l’emplacement par GPS',
    'es': 'Validación de ubicación por GPS',
  },
  'Admin schedule calendar': {
    'en': 'Admin schedule calendar',
    'fr': 'Calendrier des horaires administratifs',
    'es': 'Calendario de horarios de administración',
  },
  'Daily gross estimates': {
    'en': 'Daily gross estimates',
    'fr': 'Estimations brutes quotidiennes',
    'es': 'Estimaciones brutas diarias',
  },
  'Payroll period approval and export': {
    'en': 'Payroll period approval and export',
    'fr': 'Approbation et exportation des périodes de paie',
    'es': 'Aprobación y exportación de períodos de pago',
  },
  'Clock-in photo verification': {
    'en': 'Clock-in photo verification',
    'fr': 'Photo de vérification à l’arrivée',
    'es': 'Verificación fotográfica al fichar',
  },
  'Clock-in photo policy updated.': {
    'en': 'Clock-in photo policy updated.',
    'fr': 'La règle photo au pointage a été mise à jour.',
    'es': 'Se actualizó la política de fotos al fichar.',
  },
  'Require a photo at clock-in': {
    'en': 'Require a photo at clock-in',
    'fr': 'Exiger une photo à l’arrivée',
    'es': 'Requerir una foto al fichar',
  },
  'Default for all locations; individual locations can override. Photos are kept for 30 days.': {
    'en':
        'Default for all locations; individual locations can override. Photos are kept for 30 days.',
    'fr':
        'Politique par défaut; chaque établissement peut la remplacer. Les photos sont conservées 30 jours.',
    'es':
        'Configuración predeterminada; cada sucursal puede cambiarla. Las fotos se conservan 30 días.',
  },
  'Clock-in photo verification is not included in the current plan.': {
    'en': 'Clock-in photo verification is not included in the current plan.',
    'fr':
        'La vérification photo à l’arrivée n’est pas incluse dans le forfait actuel.',
    'es': 'El plan actual no incluye la verificación fotográfica al fichar.',
  },
  'Photo required at this location': {
    'en': 'Photo required at this location',
    'fr': 'Photo exigée à cet établissement',
    'es': 'Foto requerida en esta sucursal',
  },
  'Photo disabled at this location': {
    'en': 'Photo disabled at this location',
    'fr': 'Photo désactivée à cet établissement',
    'es': 'Foto desactivada en esta sucursal',
  },
  'Photo setting inherited from organization': {
    'en': 'Photo setting inherited from organization',
    'fr': 'Paramètre photo hérité de l’organisation',
    'es': 'Configuración de foto heredada de la organización',
  },
  'Photo of employee at clock-in': {
    'en': 'Photo of employee at clock-in',
    'fr': 'Photo de l’employé à l’arrivée',
    'es': 'Foto del empleado al fichar',
  },
  'Use the organization photo policy': {
    'en': 'Use the organization photo policy',
    'fr': 'Utiliser la règle photo de l’organisation',
    'es': 'Usar la política de fotos de la organización',
  },
  'Photo mandatory': {
    'en': 'Photo mandatory',
    'fr': 'Photo obligatoire',
    'es': 'Foto obligatoria',
  },
  'Photo not required': {
    'en': 'Photo not required',
    'fr': 'Photo non requise',
    'es': 'Foto no requerida',
  },
  'If required, the employee must accept a photo to start a shift.': {
    'en': 'If required, the employee must accept a photo to start a shift.',
    'fr':
        'Si elle est exigée, l’employé doit accepter la photo pour commencer son quart.',
    'es':
        'Si se requiere, el empleado debe aceptar la foto para iniciar el turno.',
  },
  'Clock-in photo required': {
    'en': 'Clock-in photo required',
    'fr': 'Photo requise pour pointer l’arrivée',
    'es': 'Se requiere una foto para fichar',
  },
  'The live camera preview is not saved. If you accept, one photo will be attached to this shift, kept for 30 days, and visible to organization administrators and assigned location managers. No audio is recorded.': {
    'en':
        'The live camera preview is not saved. If you accept, one photo will be attached to this shift, kept for 30 days, and visible to organization administrators and assigned location managers. No audio is recorded.',
    'fr':
        'L’aperçu en direct n’est pas enregistré. Si vous acceptez, une photo sera jointe à ce quart, conservée 30 jours et visible aux administrateurs et aux gestionnaires de l’établissement. Aucun son n’est enregistré.',
    'es':
        'La vista previa en vivo no se guarda. Si aceptas, se adjuntará una foto a este turno, se conservará 30 días y será visible para administradores y managers asignados a la sucursal. No se graba audio.',
  },
  'Cancel clock-in': {
    'en': 'Cancel clock-in',
    'fr': 'Annuler le pointage',
    'es': 'Cancelar fichaje',
  },
  'Accept and take photo': {
    'en': 'Accept and take photo',
    'fr': 'Accepter et prendre la photo',
    'es': 'Aceptar y tomar foto',
  },
  'Starting the camera…': {
    'en': 'Starting the camera…',
    'fr': 'Démarrage de la caméra…',
    'es': 'Iniciando la cámara…',
  },
  'Taking your clock-in photo…': {
    'en': 'Taking your clock-in photo…',
    'fr': 'Prise de la photo de pointage…',
    'es': 'Tomando la foto del fichaje…',
  },
  'The camera returned an empty photo. No shift was started.': {
    'en': 'The camera returned an empty photo. No shift was started.',
    'fr': 'La caméra n’a fourni aucune photo. Le quart n’a pas commencé.',
    'es': 'La cámara no produjo una foto. El turno no se inició.',
  },
  'Camera permission is required for clock-in. No shift was started.': {
    'en': 'Camera permission is required for clock-in. No shift was started.',
    'fr': 'L’autorisation de la caméra est requise. Le quart n’a pas commencé.',
    'es': 'Se necesita permiso de cámara para fichar. El turno no se inició.',
  },
  'The camera could not be opened. No shift was started.': {
    'en': 'The camera could not be opened. No shift was started.',
    'fr': 'La caméra n’a pas pu être ouverte. Le quart n’a pas commencé.',
    'es': 'No se pudo abrir la cámara. El turno no se inició.',
  },
  'The camera could not be closed safely. No shift was started.': {
    'en': 'The camera could not be closed safely. No shift was started.',
    'fr':
        'La caméra n’a pas pu être fermée correctement. Le quart n’a pas commencé.',
    'es': 'No se pudo cerrar la cámara correctamente. El turno no se inició.',
  },
  'Accept and capture the required photo before clocking in.': {
    'en': 'Accept and capture the required photo before clocking in.',
    'fr': 'Acceptez et prenez la photo requise avant de pointer votre arrivée.',
    'es': 'Acepta y toma la foto requerida antes de fichar.',
  },
  'This location does not require a clock-in photo.': {
    'en': 'This location does not require a clock-in photo.',
    'fr': 'Cet établissement n’exige pas de photo au pointage.',
    'es': 'Esta sucursal no requiere una foto al fichar.',
  },
  'Clock-in photos can only be submitted when starting a shift.': {
    'en': 'Clock-in photos can only be submitted when starting a shift.',
    'fr':
        'Les photos de pointage ne peuvent être envoyées qu’au début d’un quart.',
    'es': 'Las fotos solo se pueden enviar al iniciar un turno.',
  },
  'The clock-in photo upload is invalid.': {
    'en': 'The clock-in photo upload is invalid.',
    'fr': 'Le téléversement de la photo de pointage est invalide.',
    'es': 'La carga de la foto de fichaje no es válida.',
  },
  'The clock-in photo must be smaller than 4 MB.': {
    'en': 'The clock-in photo must be smaller than 4 MB.',
    'fr': 'La photo de pointage doit faire moins de 4 Mo.',
    'es': 'La foto de fichaje debe ser menor de 4 MB.',
  },
  'The clock-in photo must be a JPEG image.': {
    'en': 'The clock-in photo must be a JPEG image.',
    'fr': 'La photo de pointage doit être une image JPEG.',
    'es': 'La foto de fichaje debe ser una imagen JPEG.',
  },
  'The clock-in photo dimensions are invalid.': {
    'en': 'The clock-in photo dimensions are invalid.',
    'fr': 'Les dimensions de la photo de pointage sont invalides.',
    'es': 'Las dimensiones de la foto de fichaje no son válidas.',
  },
  'The clock-in photo could not be read.': {
    'en': 'The clock-in photo could not be read.',
    'fr': 'La photo de pointage n’a pas pu être lue.',
    'es': 'No se pudo leer la foto de fichaje.',
  },
  'The required clock-in photo could not be stored. The shift was not started; ask a manager.': {
    'en':
        'The required clock-in photo could not be stored. The shift was not started; ask a manager.',
    'fr':
        'La photo requise n’a pas pu être stockée. Le quart n’a pas commencé; demandez l’aide d’un gestionnaire.',
    'es':
        'No se pudo guardar la foto requerida. El turno no se inició; pide ayuda a un manager.',
  },
  'Clock-in cancelled. No photo was saved and no shift was started.': {
    'en': 'Clock-in cancelled. No photo was saved and no shift was started.',
    'fr': 'Pointage annulé. Aucune photo ni aucun quart n’a été enregistré.',
    'es': 'Fichaje cancelado. No se guardó una foto ni se inició el turno.',
  },
  'Live camera preview · no photo saved yet': {
    'en': 'Live camera preview · no photo saved yet',
    'fr': 'Aperçu caméra en direct · aucune photo enregistrée',
    'es': 'Vista previa en vivo · todavía no se guarda una foto',
  },
  'Clock-in photo': {
    'en': 'Clock-in photo',
    'fr': 'Photo de pointage',
    'es': 'Foto de fichaje',
  },
  'Employee clock-in photo': {
    'en': 'Employee clock-in photo',
    'fr': 'Photo de pointage de l’employé',
    'es': 'Foto de fichaje del empleado',
  },
  'Captured': {'en': 'Captured', 'fr': 'Prise le', 'es': 'Capturada'},
  'Automatically deleted': {
    'en': 'Automatically deleted',
    'fr': 'Suppression automatique',
    'es': 'Eliminación automática',
  },
  'Loading photo…': {
    'en': 'Loading photo…',
    'fr': 'Chargement de la photo…',
    'es': 'Cargando foto…',
  },
  'View clock-in photo': {
    'en': 'View clock-in photo',
    'fr': 'Voir la photo de pointage',
    'es': 'Ver foto de fichaje',
  },
  'The clock-in photo could not be loaded.': {
    'en': 'The clock-in photo could not be loaded.',
    'fr': 'La photo de pointage n’a pas pu être chargée.',
    'es': 'No se pudo cargar la foto del fichaje.',
  },
  'Nómina': {'en': 'Payroll', 'fr': 'Paie', 'es': 'Nómina'},
  'Turnos recientes': {
    'en': 'Recent shifts',
    'fr': 'Quarts récents',
    'es': 'Turnos recientes',
  },
  'Mostrando hasta los 100 turnos más recientes según los filtros.': {
    'en': 'Showing up to the 100 most recent shifts for these filters.',
    'fr': 'Jusqu’aux 100 quarts les plus récents pour ces filtres.',
    'es': 'Mostrando hasta los 100 turnos más recientes según los filtros.',
  },
  'hours worked': {
    'en': 'hours worked',
    'fr': 'heures travaillées',
    'es': 'horas trabajadas',
  },
  'Information unavailable': {
    'en': 'Information unavailable',
    'fr': 'Information non disponible',
    'es': 'Información no disponible',
  },
  'Sin validación GPS': {
    'en': 'GPS not checked',
    'fr': 'GPS non vérifié',
    'es': 'Sin validación GPS',
  },
  'Accuracy': {'en': 'Accuracy', 'fr': 'Précision', 'es': 'Precisión'},
  'Distance': {'en': 'Distance', 'fr': 'Distance', 'es': 'Distancia'},
  'Clock-in validation': {
    'en': 'Clock-in validation',
    'fr': 'Validation à l’arrivée',
    'es': 'Validación de entrada',
  },
  'Clock-out validation': {
    'en': 'Clock-out validation',
    'fr': 'Validation au départ',
    'es': 'Validación de salida',
  },
  'Not included': {
    'en': 'Not included',
    'fr': 'Non inclus',
    'es': 'No incluido',
  },
  'Rate changes during this shift.': {
    'en': 'Rate changes during this shift.',
    'fr': 'Le taux change pendant ce quart.',
    'es': 'La tarifa cambia durante este turno.',
  },
  'Gross base estimate; statutory holiday pay is shown separately.': {
    'en': 'Gross base estimate; statutory holiday pay is shown separately.',
    'fr':
        'Estimation brute de base; l’indemnité de jour férié est présentée séparément.',
    'es': 'Estimación del bruto base; el pago festivo se muestra por separado.',
  },
  'Confirm break records before relying on hours or pay.': {
    'en': 'Confirm break records before relying on hours or pay.',
    'fr': 'Confirmez les pauses avant de vous fier aux heures ou au salaire.',
    'es': 'Confirma las pausas antes de confiar en las horas o el pago.',
  },
  'Classify all breaks before relying on payable hours or gross pay.': {
    'en': 'Classify all breaks before relying on payable hours or gross pay.',
    'fr':
        'Classez toutes les pauses avant de vous fier aux heures payables ou au brut.',
    'es':
        'Clasifica todas las pausas antes de confiar en las horas pagables o el bruto.',
  },
  'Shift detail is not included in the current plan.': {
    'en': 'Shift detail is not included in the current plan.',
    'fr': 'Le détail des quarts n’est pas inclus dans le forfait actuel.',
    'es': 'El plan actual no incluye el detalle de turnos.',
  },
  'Load shift detail': {
    'en': 'Load shift detail',
    'fr': 'Charger le détail du quart',
    'es': 'Cargar detalle del turno',
  },
  'Daily shift breakdown': {
    'en': 'Daily shift breakdown',
    'fr': 'Détail quotidien du quart',
    'es': 'Desglose diario del turno',
  },
  'Holiday pay estimate': {
    'en': 'Holiday pay estimate',
    'fr': 'Estimation de l’indemnité de jour férié',
    'es': 'Estimación del pago festivo',
  },
  'Work premium estimate': {
    'en': 'Work premium estimate',
    'fr': 'Estimation de la prime de travail',
    'es': 'Estimación de la prima por trabajo',
  },
  'Pay details are only available to admins when gross estimates are included in the plan.': {
    'en':
        'Pay details are only available to admins when gross estimates are included in the plan.',
    'fr':
        'Les détails de paie sont réservés aux administrateurs et aux forfaits incluant les estimations brutes.',
    'es':
        'Los detalles de pago solo están disponibles para administradores si el plan incluye estimaciones brutas.',
  },
  'View audit': {
    'en': 'View audit',
    'fr': 'Voir l’audit',
    'es': 'Ver auditoría',
  },
  'Break tracking': {
    'en': 'Break tracking',
    'fr': 'Suivi des pauses',
    'es': 'Registro de pausas',
  },
  'Unassigned / legacy': {
    'en': 'Unassigned / legacy',
    'fr': 'Non attribué / ancien',
    'es': 'Sin asignar / antiguo',
  },
  'Retry': {'en': 'Retry', 'fr': 'Réessayer', 'es': 'Reintentar'},
  'Annual salary allocation is shown as an hourly-equivalent labor estimate.': {
    'en':
        'Annual salary allocation is shown as an hourly-equivalent labor estimate.',
    'fr':
        'La répartition du salaire annuel est présentée comme une estimation horaire équivalente.',
    'es':
        'La asignación del salario anual se muestra como una estimación de costo horario equivalente.',
  },
  'Payable hours could not be determined.': {
    'en': 'Payable hours could not be determined.',
    'fr': 'Les heures payables n’ont pas pu être déterminées.',
    'es': 'No se pudieron determinar las horas pagables.',
  },
  'This shift spans more than one year. Review its time and break records manually before using pay estimates.': {
    'en':
        'This shift spans more than one year. Review its time and break records manually before using pay estimates.',
    'fr':
        'Ce quart dépasse un an. Vérifiez manuellement les heures et les pauses avant d’utiliser les estimations de paie.',
    'es':
        'Este turno abarca más de un año. Revisa manualmente sus horas y pausas antes de usar estimaciones de pago.',
  },
  'This legacy shift has no assigned location, so paid hours and gross pay cannot be calculated.': {
    'en':
        'This legacy shift has no assigned location, so paid hours and gross pay cannot be calculated.',
    'fr':
        'Ce quart historique n’a pas d’établissement attribué; les heures payables et le salaire brut ne peuvent pas être calculés.',
    'es':
        'Este turno histórico no tiene una sucursal asignada; no se pueden calcular las horas pagables ni el salario bruto.',
  },
  'Detailed attendance data is unavailable for this shift. Verify its location and time records.': {
    'en':
        'Detailed attendance data is unavailable for this shift. Verify its location and time records.',
    'fr':
        'Les données de présence détaillées ne sont pas disponibles. Vérifiez l’établissement et les heures du quart.',
    'es':
        'No hay datos detallados de asistencia para este turno. Verifica la sucursal y los registros de hora.',
  },
  'A complete gross estimate is not available for every part of this shift.': {
    'en':
        'A complete gross estimate is not available for every part of this shift.',
    'fr':
        'Une estimation brute complète n’est pas disponible pour chaque partie du quart.',
    'es': 'No hay una estimación bruta completa para cada parte de este turno.',
  },
  'The server returned invalid payroll data.': {
    'en': 'The server returned invalid payroll data.',
    'fr': 'Le serveur a renvoyé des données de paie invalides.',
    'es': 'El servidor devolvió datos de nómina no válidos.',
  },
  'Enter a pay date offset from 0 to 31 days.': {
    'en': 'Enter a pay date offset from 0 to 31 days.',
    'fr': 'Saisissez un délai de paie de 0 à 31 jours.',
    'es': 'Indica un desfase de pago de 0 a 31 días.',
  },
  'Provide a schedule change reason (5–500 characters).': {
    'en': 'Provide a schedule change reason (5–500 characters).',
    'fr': 'Indiquez le motif du changement (5 à 500 caractères).',
    'es': 'Indica el motivo del cambio (5–500 caracteres).',
  },
  'Choose an anchor date for this pay period.': {
    'en': 'Choose an anchor date for this pay period.',
    'fr': 'Choisissez une date de référence pour cette période de paie.',
    'es': 'Elige una fecha de referencia para este período de pago.',
  },
  'Pay schedule saved.': {
    'en': 'Pay schedule saved.',
    'fr': 'Calendrier de paie enregistré.',
    'es': 'Se guardó el período de pago.',
  },
  'Payroll draft created.': {
    'en': 'Payroll draft created.',
    'fr': 'Le brouillon de paie a été créé.',
    'es': 'Se creó el borrador de nómina.',
  },
  'Payroll draft refreshed.': {
    'en': 'Payroll draft refreshed.',
    'fr': 'Le brouillon de paie a été actualisé.',
    'es': 'Se actualizó el borrador de nómina.',
  },
  'Payroll run approved.': {
    'en': 'Payroll run approved.',
    'fr': 'La période de paie a été approuvée.',
    'es': 'Se aprobó el período de nómina.',
  },
  'Lock payroll run?': {
    'en': 'Lock payroll run?',
    'fr': 'Verrouiller la période de paie?',
    'es': '¿Bloquear el período de nómina?',
  },
  'Locking freezes this approved snapshot and enables CSV export.': {
    'en': 'Locking freezes this approved snapshot and enables CSV export.',
    'fr':
        'Le verrouillage fige cet instantané approuvé et active l’exportation CSV.',
    'es':
        'El bloqueo congela esta versión aprobada y habilita la exportación CSV.',
  },
  'Payroll run locked.': {
    'en': 'Payroll run locked.',
    'fr': 'La période de paie a été verrouillée.',
    'es': 'Se bloqueó el período de nómina.',
  },
  'CSV export downloaded.': {
    'en': 'CSV export downloaded.',
    'fr': 'Le fichier CSV a été téléchargé.',
    'es': 'Se descargó el archivo CSV.',
  },
  'Weekly': {'en': 'Weekly', 'fr': 'Hebdomadaire', 'es': 'Semanal'},
  'Payroll period approval and export are not included in this plan.': {
    'en': 'Payroll period approval and export are not included in this plan.',
    'fr':
        'L’approbation et l’exportation des périodes de paie ne sont pas incluses dans ce forfait.',
    'es':
        'Este plan no incluye la aprobación ni la exportación de períodos de nómina.',
  },
  'Every two weeks': {
    'en': 'Every two weeks',
    'fr': 'Toutes les deux semaines',
    'es': 'Cada dos semanas',
  },
  'Twice a month (1–15 and 16–end)': {
    'en': 'Twice a month (1–15 and 16–end)',
    'fr': 'Deux fois par mois (1–15 et 16–fin)',
    'es': 'Dos veces al mes (1–15 y 16–fin)',
  },
  'Monthly': {'en': 'Monthly', 'fr': 'Mensuel', 'es': 'Mensual'},
  'Locked': {'en': 'Locked', 'fr': 'Verrouillé', 'es': 'Bloqueado'},
  'Draft': {'en': 'Draft', 'fr': 'Brouillon', 'es': 'Borrador'},
  'Unavailable': {
    'en': 'Unavailable',
    'fr': 'Indisponible',
    'es': 'No disponible',
  },
  'Pay schedule': {
    'en': 'Pay schedule',
    'fr': 'Calendrier de paie',
    'es': 'Período de pago',
  },
  'Configure when each payroll period starts and the number of days until payday.': {
    'en':
        'Configure when each payroll period starts and the number of days until payday.',
    'fr':
        'Configurez le début de chaque période de paie et le délai avant le jour de paie.',
    'es':
        'Configura cuándo inicia cada período y cuántos días después será el pago.',
  },
  'Pay frequency': {
    'en': 'Pay frequency',
    'fr': 'Fréquence de paie',
    'es': 'Frecuencia de pago',
  },
  'First period start date': {
    'en': 'First period start date',
    'fr': 'Date de début de la première période',
    'es': 'Fecha inicial del primer período',
  },
  'Days after period end until payday': {
    'en': 'Days after period end until payday',
    'fr': 'Jours entre la fin de période et le paiement',
    'es': 'Días desde el fin del período hasta el pago',
  },
  'Reason for schedule change (required)': {
    'en': 'Reason for schedule change (required)',
    'fr': 'Motif du changement de calendrier (obligatoire)',
    'es': 'Motivo del cambio de período (obligatorio)',
  },
  'Save pay schedule': {
    'en': 'Save pay schedule',
    'fr': 'Enregistrer le calendrier de paie',
    'es': 'Guardar período de pago',
  },
  'Save a pay schedule to create payroll periods.': {
    'en': 'Save a pay schedule to create payroll periods.',
    'fr': 'Enregistrez un calendrier pour créer des périodes de paie.',
    'es': 'Guarda un período de pago para crear nóminas.',
  },
  'Previous period': {
    'en': 'Previous period',
    'fr': 'Période précédente',
    'es': 'Período anterior',
  },
  'Next period': {
    'en': 'Next period',
    'fr': 'Période suivante',
    'es': 'Próximo período',
  },
  'Pay date': {'en': 'Pay date', 'fr': 'Date de paie', 'es': 'Fecha de pago'},
  'No payroll run for this period.': {
    'en': 'No payroll run for this period.',
    'fr': 'Aucune période de paie n’existe pour cette période.',
    'es': 'No existe una nómina para este período.',
  },
  'Create draft': {
    'en': 'Create draft',
    'fr': 'Créer un brouillon',
    'es': 'Crear borrador',
  },
  'Payroll review': {
    'en': 'Payroll review',
    'fr': 'Révision de la paie',
    'es': 'Revisión de nómina',
  },
  'Estimated gross total': {
    'en': 'Estimated gross total',
    'fr': 'Total brut estimé',
    'es': 'Total bruto estimado',
  },
  'Lines': {'en': 'Lines', 'fr': 'Lignes', 'es': 'Líneas'},
  'Requires review': {
    'en': 'Requires review',
    'fr': 'À réviser',
    'es': 'Requiere revisión',
  },
  'Gross base estimate only. No overtime, deductions, tax withholding, or net pay is calculated.': {
    'en':
        'Gross base estimate only. No overtime, deductions, tax withholding, or net pay is calculated.',
    'fr':
        'Estimation du salaire brut de base uniquement. Les heures supplémentaires, retenues, impôts et le salaire net ne sont pas calculés.',
    'es':
        'Solo es una estimación del salario bruto base. No se calculan horas extra, deducciones, retenciones ni salario neto.',
  },
  'Refresh draft': {
    'en': 'Refresh draft',
    'fr': 'Actualiser le brouillon',
    'es': 'Actualizar borrador',
  },
  'Review and approve': {
    'en': 'Review and approve',
    'fr': 'Réviser et approuver',
    'es': 'Revisar y aprobar',
  },
  'Lock run': {
    'en': 'Lock run',
    'fr': 'Verrouiller la période',
    'es': 'Bloquear período',
  },
  'Download Excel-compatible CSV': {
    'en': 'Download Excel-compatible CSV',
    'fr': 'Télécharger le CSV compatible avec Excel',
    'es': 'Descargar CSV compatible con Excel',
  },
  'No attendance lines were found for this period.': {
    'en': 'No attendance lines were found for this period.',
    'fr': 'Aucune ligne de présence pour cette période.',
    'es': 'No se encontraron turnos para este período.',
  },
  'Salary period amount': {
    'en': 'Salary period amount',
    'fr': 'Montant salarial de la période',
    'es': 'Salario del período',
  },
  'Salary attendance detail': {
    'en': 'Salary attendance detail',
    'fr': 'Détail des présences — salaire annuel',
    'es': 'Detalle de asistencia — salario anual',
  },
  'Hourly shift': {
    'en': 'Hourly shift',
    'fr': 'Quart horaire',
    'es': 'Turno por hora',
  },
  'Estimated': {'en': 'Estimated', 'fr': 'Estimé', 'es': 'Estimado'},
  'Informational': {
    'en': 'Informational',
    'fr': 'Informatif',
    'es': 'Informativo',
  },
  'Employee': {'en': 'Employee', 'fr': 'Employé', 'es': 'Empleado'},
  'payable hours': {
    'en': 'payable hours',
    'fr': 'heures payables',
    'es': 'horas pagables',
  },
  'Unpaid breaks': {
    'en': 'Unpaid breaks',
    'fr': 'Pauses non rémunérées',
    'es': 'Pausas no pagadas',
  },
  'minutes': {'en': 'minutes', 'fr': 'minutes', 'es': 'minutos'},
  'Review and approve payroll': {
    'en': 'Review and approve payroll',
    'fr': 'Réviser et approuver la paie',
    'es': 'Revisar y aprobar nómina',
  },
  'This run has': {
    'en': 'This run has',
    'fr': 'Cette période comporte',
    'es': 'Este período tiene',
  },
  'items requiring review. Verify them before approval.': {
    'en': 'items requiring review. Verify them before approval.',
    'fr': 'éléments à réviser. Vérifiez-les avant l’approbation.',
    'es': 'elementos por revisar. Verifícalos antes de aprobar.',
  },
  'Verify the time and gross estimates before approval.': {
    'en': 'Verify the time and gross estimates before approval.',
    'fr': 'Vérifiez les heures et les estimations brutes avant l’approbation.',
    'es': 'Verifica las horas y las estimaciones brutas antes de aprobar.',
  },
  'I reviewed and acknowledge these flags.': {
    'en': 'I reviewed and acknowledge these flags.',
    'fr': 'J’ai vérifié et reconnais ces indicateurs.',
    'es': 'Revisé y acepto estas advertencias.',
  },
  'Approval reason (required)': {
    'en': 'Approval reason (required)',
    'fr': 'Motif d’approbation (obligatoire)',
    'es': 'Motivo de aprobación (obligatorio)',
  },
  'Approval note (optional)': {
    'en': 'Approval note (optional)',
    'fr': 'Note d’approbation (facultative)',
    'es': 'Nota de aprobación (opcional)',
  },
  'Acknowledge the review flags and provide a reason (at least 5 characters).': {
    'en':
        'Acknowledge the review flags and provide a reason (at least 5 characters).',
    'fr':
        'Reconnaissez les indicateurs et fournissez un motif (au moins 5 caractères).',
    'es': 'Acepta las advertencias e indica un motivo (mínimo 5 caracteres).',
  },
  'Approve run': {
    'en': 'Approve run',
    'fr': 'Approuver',
    'es': 'Aprobar nómina',
  },
  'Calendario de horarios': {
    'en': 'Schedule calendar',
    'fr': 'Calendrier des horaires',
    'es': 'Calendario de horarios',
  },
  'Revisa turnos, días libres, cierres y asistencia real.': {
    'en': 'Review shifts, days off, closures, and actual attendance.',
    'fr': 'Consultez les quarts, congés, fermetures et présences réelles.',
    'es': 'Revisa turnos, días libres, cierres y asistencia real.',
  },
  'Mes anterior': {
    'en': 'Previous month',
    'fr': 'Mois précédent',
    'es': 'Mes anterior',
  },
  'Mes siguiente': {
    'en': 'Next month',
    'fr': 'Mois suivant',
    'es': 'Mes siguiente',
  },
  'Trabajado': {'en': 'Worked', 'fr': 'Travaillé', 'es': 'Trabajado'},
  'Personas que trabajaron': {
    'en': 'Employees who worked',
    'fr': 'Employés ayant travaillé',
    'es': 'Personas que trabajaron',
  },
  'Horas reales': {
    'en': 'Actual hours',
    'fr': 'Heures réelles',
    'es': 'Horas reales',
  },
  'Horas transcurridas': {
    'en': 'Elapsed hours',
    'fr': 'Heures écoulées',
    'es': 'Horas transcurridas',
  },
  'Horas programadas': {
    'en': 'Scheduled hours',
    'fr': 'Heures planifiées',
    'es': 'Horas programadas',
  },
  'Día libre': {'en': 'Day off', 'fr': 'Congé', 'es': 'Día libre'},
  'Cierre / festivo': {
    'en': 'Closure / holiday',
    'fr': 'Fermeture / jour férié',
    'es': 'Cierre / festivo',
  },
  'Cierre': {'en': 'Closure', 'fr': 'Fermeture', 'es': 'Cierre'},
  'Calendario actualizado.': {
    'en': 'Calendar updated.',
    'fr': 'Calendrier mis à jour.',
    'es': 'Calendario actualizado.',
  },
  'Employees': {'en': 'Employees', 'fr': 'Employés', 'es': 'Empleados'},
  'Cancel': {'en': 'Cancel', 'fr': 'Annuler', 'es': 'Cancelar'},
  'Save': {'en': 'Save', 'fr': 'Enregistrer', 'es': 'Guardar'},
  'Selecciona un día para consultar o modificar su programación.': {
    'en': 'Select a day to review or change its schedule.',
    'fr': 'Sélectionnez un jour pour consulter ou modifier l’horaire.',
    'es': 'Selecciona un día para consultar o modificar su programación.',
  },
  'Calendario no disponible': {
    'en': 'Calendar unavailable',
    'fr': 'Calendrier non disponible',
    'es': 'Calendario no disponible',
  },
  'El plan actual no incluye el calendario de horarios.': {
    'en': 'The current plan does not include the schedule calendar.',
    'fr': 'Le forfait actuel n’inclut pas le calendrier des horaires.',
    'es': 'El plan actual no incluye el calendario de horarios.',
  },
  'Sin eventos': {
    'en': 'No events',
    'fr': 'Aucun événement',
    'es': 'Sin eventos',
  },
  'No hay horarios ni fichajes registrados para esta fecha.': {
    'en': 'There are no shifts or time punches for this date.',
    'fr': 'Aucun quart ni pointage n’est enregistré pour cette date.',
    'es': 'No hay horarios ni fichajes registrados para esta fecha.',
  },
  'Asignar turno': {
    'en': 'Assign shift',
    'fr': 'Attribuer un quart',
    'es': 'Asignar turno',
  },
  'Asignar día libre': {
    'en': 'Assign day off',
    'fr': 'Attribuer un congé',
    'es': 'Asignar día libre',
  },
  'Cerrar empresa o sucursal': {
    'en': 'Close organization or location',
    'fr': 'Fermer l’organisation ou l’établissement',
    'es': 'Cerrar empresa o sucursal',
  },
  'Exigir validación GPS en la organización': {
    'en': 'Require GPS validation for the organization',
    'fr': 'Exiger la validation GPS pour l’organisation',
    'es': 'Exigir validación GPS en la organización',
  },
  'Se puede sobrescribir por sucursal o empleado.': {
    'en': 'This can be overridden by location or employee.',
    'fr': 'Ce réglage peut être remplacé pour un établissement ou un employé.',
    'es': 'Se puede sobrescribir por sucursal o empleado.',
  },
  'Esta función no está incluida en el plan actual.': {
    'en': 'This feature is not included in the current plan.',
    'fr': 'Cette fonctionnalité n’est pas incluse dans le forfait actuel.',
    'es': 'Esta función no está incluida en el plan actual.',
  },
  'Validación de ubicación': {
    'en': 'Location validation',
    'fr': 'Validation de l’emplacement',
    'es': 'Validación de ubicación',
  },
  'Validación GPS para esta sucursal': {
    'en': 'GPS validation for this location',
    'fr': 'Validation GPS pour cet établissement',
    'es': 'Validación GPS para esta sucursal',
  },
  'Usar la política heredada': {
    'en': 'Inherit the current policy',
    'fr': 'Hériter de la politique actuelle',
    'es': 'Usar la política heredada',
  },
  'GPS obligatorio': {
    'en': 'GPS required',
    'fr': 'GPS obligatoire',
    'es': 'GPS obligatorio',
  },
  'GPS no requerido': {
    'en': 'GPS not required',
    'fr': 'GPS non requis',
    'es': 'GPS no requerido',
  },
  'La validación GPS no está incluida en el plan actual.': {
    'en': 'GPS validation is not included in the current plan.',
    'fr': 'La validation GPS n’est pas incluse dans le forfait actuel.',
    'es': 'La validación GPS no está incluida en el plan actual.',
  },
  'This setting applies to all of this employee’s locations.': {
    'en': 'This setting applies to all of this employee’s locations.',
    'fr': 'Ce réglage s’applique à tous les établissements de cet employé.',
    'es': 'Este ajuste se aplica a todas las sucursales de este empleado.',
  },
  'Location validation': {
    'en': 'Location validation',
    'fr': 'Validation de l’emplacement',
    'es': 'Validación de ubicación',
  },
  'Effective': {'en': 'Effective', 'fr': 'En vigueur', 'es': 'Efectivo'},
  'Required': {'en': 'Required', 'fr': 'Obligatoire', 'es': 'Obligatorio'},
  'Not required': {
    'en': 'Not required',
    'fr': 'Non requis',
    'es': 'No requerido',
  },
  'Use location or organization default': {
    'en': 'Use location or organization default',
    'fr': 'Utiliser le réglage de l’établissement ou de l’organisation',
    'es': 'Usar el valor predeterminado de la sucursal o la organización',
  },
  'Require GPS': {
    'en': 'Require GPS',
    'fr': 'Exiger le GPS',
    'es': 'Exigir GPS',
  },
  'Do not require GPS': {
    'en': 'Do not require GPS',
    'fr': 'Ne pas exiger le GPS',
    'es': 'No exigir GPS',
  },
  'Choose a work location': {
    'en': 'Choose a work location',
    'fr': 'Choisissez un établissement',
    'es': 'Elige una sucursal',
  },
  'GPS validation required': {
    'en': 'GPS validation required',
    'fr': 'Validation GPS obligatoire',
    'es': 'Se requiere validación GPS',
  },
  'GPS validation not required': {
    'en': 'GPS validation not required',
    'fr': 'Validation GPS non requise',
    'es': 'No se requiere validación GPS',
  },
  'What would you like to do?': {
    'en': 'What would you like to do?',
    'fr': 'Que souhaitez-vous faire?',
    'es': '¿Qué deseas hacer?',
  },
  'Start break': {
    'en': 'Start break',
    'fr': 'Commencer une pause',
    'es': 'Iniciar pausa',
  },
  'Break started': {
    'en': 'Break started',
    'fr': 'Pause commencée',
    'es': 'Pausa iniciada',
  },
  'Break ended': {
    'en': 'Break ended',
    'fr': 'Pause terminée',
    'es': 'Pausa terminada',
  },
  'Break action cancelled.': {
    'en': 'Break action cancelled.',
    'fr': 'Action de pause annulée.',
    'es': 'Acción de pausa cancelada.',
  },
  'Break in progress': {
    'en': 'Break in progress',
    'fr': 'Pause en cours',
    'es': 'Pausa en curso',
  },
  'End this break now?': {
    'en': 'End this break now?',
    'fr': 'Terminer cette pause maintenant?',
    'es': '¿Terminar esta pausa ahora?',
  },
  'Keep break open': {
    'en': 'Keep break open',
    'fr': 'Continuer la pause',
    'es': 'Continuar la pausa',
  },
  'End break': {
    'en': 'End break',
    'fr': 'Terminer la pause',
    'es': 'Terminar pausa',
  },
  'Choose an attendance action to continue.': {
    'en': 'Choose an attendance action to continue.',
    'fr': 'Choisissez une action de présence pour continuer.',
    'es': 'Elige una acción de asistencia para continuar.',
  },
  'End your break before clocking out.': {
    'en': 'End your break before clocking out.',
    'fr': 'Terminez votre pause avant de pointer votre départ.',
    'es': 'Termina la pausa antes de marcar la salida.',
  },
  'End your current break first.': {
    'en': 'End your current break first.',
    'fr': 'Terminez d’abord votre pause en cours.',
    'es': 'Termina primero la pausa actual.',
  },
  'There is no active break to end.': {
    'en': 'There is no active break to end.',
    'fr': 'Aucune pause en cours à terminer.',
    'es': 'No hay una pausa activa que terminar.',
  },
  'You are already clocked in.': {
    'en': 'You are already clocked in.',
    'fr': 'Votre entrée est déjà enregistrée.',
    'es': 'Ya registraste la entrada.',
  },
  'Clock in before recording this action.': {
    'en': 'Clock in before recording this action.',
    'fr': 'Pointez votre entrée avant d’enregistrer cette action.',
    'es': 'Registra la entrada antes de realizar esta acción.',
  },
  'Confirm your break record': {
    'en': 'Confirm your break record',
    'fr': 'Confirmez votre registre de pauses',
    'es': 'Confirma el registro de pausas',
  },
  'Did you record all breaks taken during this shift?': {
    'en': 'Did you record all breaks taken during this shift?',
    'fr': 'Avez-vous enregistré toutes les pauses prises pendant ce quart?',
    'es': '¿Registraste todas las pausas de este turno?',
  },
  'Needs manager review': {
    'en': 'Needs manager review',
    'fr': 'À faire vérifier par un gestionnaire',
    'es': 'Requiere revisión del administrador',
  },
  'All breaks recorded': {
    'en': 'All breaks recorded',
    'fr': 'Toutes les pauses sont enregistrées',
    'es': 'Todas las pausas están registradas',
  },
  'Clock-out cancelled.': {
    'en': 'Clock-out cancelled.',
    'fr': 'Pointage de départ annulé.',
    'es': 'Se canceló la salida.',
  },
  'Break interval': {
    'en': 'Break interval',
    'fr': 'Intervalle de pause',
    'es': 'Intervalo de pausa',
  },
  'Payment classification': {
    'en': 'Payment classification',
    'fr': 'Classification de rémunération',
    'es': 'Clasificación de pago',
  },
  'Unclassified': {
    'en': 'Unclassified',
    'fr': 'Non classée',
    'es': 'Sin clasificar',
  },
  'Paid': {'en': 'Paid', 'fr': 'Payée', 'es': 'Pagada'},
  'Unpaid': {'en': 'Unpaid', 'fr': 'Non payée', 'es': 'No pagada'},
  'Gross estimate': {
    'en': 'Gross estimate',
    'fr': 'Estimation brute',
    'es': 'Estimación bruta',
  },
  'Gross rate': {'en': 'Gross rate', 'fr': 'Taux brut', 'es': 'Tarifa bruta'},
  'Daily gross estimates are not included in the current plan.': {
    'en': 'Daily gross estimates are not included in the current plan.',
    'fr':
        'Les estimations brutes quotidiennes ne sont pas incluses dans le forfait actuel.',
    'es': 'El plan actual no incluye estimaciones brutas diarias.',
  },
  'Unclassified breaks': {
    'en': 'Unclassified breaks',
    'fr': 'Pauses non classées',
    'es': 'Pausas sin clasificar',
  },
  'elapsed hours': {
    'en': 'elapsed hours',
    'fr': 'heures écoulées',
    'es': 'horas transcurridas',
  },
  'Hourly rate': {
    'en': 'Hourly rate',
    'fr': 'Taux horaire',
    'es': 'Tarifa por hora',
  },
  'Hourly-equivalent cost': {
    'en': 'Hourly-equivalent cost',
    'fr': 'Coût horaire équivalent',
    'es': 'Costo horario equivalente',
  },
  'Statutory holiday estimates are shown separately and are excluded from the gross total.': {
    'en':
        'Statutory holiday estimates are shown separately and are excluded from the gross total.',
    'fr':
        'Les estimations des jours fériés sont présentées séparément et exclues du total brut.',
    'es':
        'Las estimaciones de días festivos se muestran por separado y no se incluyen en el total bruto.',
  },
  'Statutory holiday': {
    'en': 'Statutory holiday',
    'fr': 'Jour férié légal',
    'es': 'Día festivo legal',
  },
  'Statutory holiday pay estimate': {
    'en': 'Statutory holiday pay estimate',
    'fr': 'Estimation de l’indemnité de jour férié',
    'es': 'Estimación del pago de día festivo',
  },
  'Additional work premium estimate': {
    'en': 'Additional work premium estimate',
    'fr': 'Estimation de la prime supplémentaire',
    'es': 'Estimación de la prima adicional por trabajo',
  },
  'Total holiday shift estimate': {
    'en': 'Total holiday shift estimate',
    'fr': 'Estimation totale du quart férié',
    'es': 'Estimación total del turno festivo',
  },
  'The shift is still in progress.': {
    'en': 'The shift is still in progress.',
    'fr': 'Le quart est toujours en cours.',
    'es': 'El turno sigue en curso.',
  },
  'The break record has not been confirmed.': {
    'en': 'The break record has not been confirmed.',
    'fr': 'Le suivi des pauses n’a pas été confirmé.',
    'es': 'No se ha confirmado el registro de pausas.',
  },
  'Classify each break as paid or unpaid.': {
    'en': 'Classify each break as paid or unpaid.',
    'fr': 'Classez chaque pause comme rémunérée ou non rémunérée.',
    'es': 'Clasifica cada pausa como pagada o no pagada.',
  },
  'No effective compensation record exists for this date.': {
    'en': 'No effective compensation record exists for this date.',
    'fr': 'Aucune rémunération en vigueur n’existe pour cette date.',
    'es': 'No hay una tarifa salarial vigente para esta fecha.',
  },
  'Needs review': {
    'en': 'Needs review',
    'fr': 'À vérifier',
    'es': 'Requiere revisión',
  },
  'Break records complete': {
    'en': 'Break records complete',
    'fr': 'Pauses entièrement consignées',
    'es': 'Registro de pausas completo',
  },
  'Add break': {
    'en': 'Add break',
    'fr': 'Ajouter une pause',
    'es': 'Añadir pausa',
  },
  'Review breaks': {
    'en': 'Review breaks',
    'fr': 'Vérifier les pauses',
    'es': 'Revisar pausas',
  },
  'Mark break record complete': {
    'en': 'Mark break record complete',
    'fr': 'Confirmer le suivi des pauses',
    'es': 'Confirmar registro de pausas',
  },
  'Breaks are unpaid only when explicitly classified as unpaid.': {
    'en': 'Breaks are unpaid only when explicitly classified as unpaid.',
    'fr': 'Une pause est non rémunérée uniquement si elle est classée ainsi.',
    'es':
        'Las pausas solo se descuentan si se clasifican explícitamente como no pagadas.',
  },
  'Horas pagables': {
    'en': 'Payable hours',
    'fr': 'Heures payables',
    'es': 'Horas pagables',
  },
  'Breaks': {'en': 'Breaks', 'fr': 'Pauses', 'es': 'Pausas'},
  'Break records incomplete': {
    'en': 'Break records incomplete',
    'fr': 'Suivi des pauses incomplet',
    'es': 'Registro de pausas incompleto',
  },
  'No breaks recorded for this shift.': {
    'en': 'No breaks recorded for this shift.',
    'fr': 'Aucune pause enregistrée pour ce quart.',
    'es': 'No hay pausas registradas para este turno.',
  },
  'Confirm that every break taken during this shift is recorded.': {
    'en': 'Confirm that every break taken during this shift is recorded.',
    'fr':
        'Confirmez que toutes les pauses prises pendant ce quart sont consignées.',
    'es': 'Confirma que se registraron todas las pausas de este turno.',
  },
  'Reason for break review': {
    'en': 'Reason for break review',
    'fr': 'Motif de la vérification des pauses',
    'es': 'Motivo de revisión de pausas',
  },
  'Save break review': {
    'en': 'Save break review',
    'fr': 'Enregistrer la vérification des pauses',
    'es': 'Guardar revisión de pausas',
  },
  'Edit break': {
    'en': 'Edit break',
    'fr': 'Modifier la pause',
    'es': 'Editar pausa',
  },
  'Break start date': {
    'en': 'Break start date',
    'fr': 'Date de début de pause',
    'es': 'Fecha inicial de la pausa',
  },
  'Break end date': {
    'en': 'Break end date',
    'fr': 'Date de fin de pause',
    'es': 'Fecha final de la pausa',
  },
  'Break start time (HH:mm)': {
    'en': 'Break start time (HH:mm)',
    'fr': 'Heure de début de pause (HH:mm)',
    'es': 'Hora de inicio de la pausa (HH:mm)',
  },
  'Break end time (HH:mm)': {
    'en': 'Break end time (HH:mm)',
    'fr': 'Heure de fin de pause (HH:mm)',
    'es': 'Hora de fin de la pausa (HH:mm)',
  },
  'Location time zone': {
    'en': 'Location time zone',
    'fr': 'Fuseau horaire de l’établissement',
    'es': 'Zona horaria de la sucursal',
  },
  'Enter a reason of at least 5 characters.': {
    'en': 'Enter a reason of at least 5 characters.',
    'fr': 'Saisissez un motif d’au moins 5 caractères.',
    'es': 'Escribe un motivo de al menos 5 caracteres.',
  },
  'Enter valid break times and a reason.': {
    'en': 'Enter valid break times and a reason.',
    'fr': 'Saisissez des heures de pause valides et un motif.',
    'es': 'Introduce horas válidas para la pausa y un motivo.',
  },
  'This is an hourly-equivalent labor-cost estimate, not the daily salary payment.': {
    'en':
        'This is an hourly-equivalent labor-cost estimate, not the daily salary payment.',
    'fr':
        'Il s’agit d’une estimation du coût horaire, et non du salaire quotidien versé.',
    'es':
        'Es una estimación del costo laboral por hora, no del salario diario pagado.',
  },
  'Base wages only; overtime, holiday premiums, vacation pay, and deductions are excluded.': {
    'en':
        'Base wages only; overtime, holiday premiums, vacation pay, and deductions are excluded.',
    'fr':
        'Salaire de base seulement; heures supplémentaires, primes fériées, vacances et retenues exclues.',
    'es':
        'Solo salario base; excluye horas extra, primas festivas, vacaciones y deducciones.',
  },
  'Sucursal seleccionada sin GPS': {
    'en': 'Location selected without GPS',
    'fr': 'Établissement sélectionné sans GPS',
    'es': 'Sucursal seleccionada sin GPS',
  },
  'Ubicación validada por GPS': {
    'en': 'Location verified by GPS',
    'fr': 'Emplacement validé par GPS',
    'es': 'Ubicación validada por GPS',
  },
  'Checking your employee code…': {
    'en': 'Checking your employee code…',
    'fr': 'Vérification de votre code employé…',
    'es': 'Verificando tu código de empleado…',
  },
  'Choose a work location to continue.': {
    'en': 'Choose a work location to continue.',
    'fr': 'Choisissez un établissement pour continuer.',
    'es': 'Elige una sucursal para continuar.',
  },
  'Date': {'en': 'Date', 'fr': 'Date', 'es': 'Fecha'},
  'Fecha inicial': {
    'en': 'Start date',
    'fr': 'Date de début',
    'es': 'Fecha inicial',
  },
  'Fecha final': {'en': 'End date', 'fr': 'Date de fin', 'es': 'Fecha final'},
  'Work location': {
    'en': 'Work location',
    'fr': 'Établissement de travail',
    'es': 'Sucursal de trabajo',
  },
  'Apply to location': {
    'en': 'Apply to location',
    'fr': 'Appliquer à l’établissement',
    'es': 'Aplicar a la sucursal',
  },
  'All locations': {
    'en': 'All locations',
    'fr': 'Tous les établissements',
    'es': 'Todas las sucursales',
  },
  'Select all': {
    'en': 'Select all',
    'fr': 'Tout sélectionner',
    'es': 'Seleccionar todos',
  },
  'Clear': {'en': 'Clear', 'fr': 'Effacer', 'es': 'Limpiar'},
  'No employees are assigned here.': {
    'en': 'No employees are assigned here.',
    'fr': 'Aucun employé n’est affecté à cet établissement.',
    'es': 'No hay empleados asignados aquí.',
  },
  'Start time (HH:mm)': {
    'en': 'Start time (HH:mm)',
    'fr': 'Heure de début (HH:mm)',
    'es': 'Hora de inicio (HH:mm)',
  },
  'End time (HH:mm)': {
    'en': 'End time (HH:mm)',
    'fr': 'Heure de fin (HH:mm)',
    'es': 'Hora de fin (HH:mm)',
  },
  'Unpaid break (minutes)': {
    'en': 'Unpaid break (minutes)',
    'fr': 'Pause non rémunérée (minutes)',
    'es': 'Pausa no remunerada (minutos)',
  },
  'Note (optional)': {
    'en': 'Note (optional)',
    'fr': 'Note (facultative)',
    'es': 'Nota (opcional)',
  },
  'Reason': {'en': 'Reason', 'fr': 'Motif', 'es': 'Motivo'},
  'Select at least one employee.': {
    'en': 'Select at least one employee.',
    'fr': 'Sélectionnez au moins un employé.',
    'es': 'Selecciona al menos un empleado.',
  },
  'Select no more than 500 employees at once.': {
    'en': 'Select no more than 500 employees at once.',
    'fr': 'Sélectionnez au plus 500 employés à la fois.',
    'es': 'Selecciona como máximo 500 empleados a la vez.',
  },
  'Enter a reason for this calendar change.': {
    'en': 'Enter a reason for this calendar change.',
    'fr': 'Saisissez le motif de ce changement au calendrier.',
    'es': 'Indica el motivo de este cambio en el calendario.',
  },
  'Enter a valid closure date range.': {
    'en': 'Enter a valid closure date range.',
    'fr': 'Saisissez une plage de dates de fermeture valide.',
    'es': 'Introduce un rango válido para el cierre.',
  },
  'Enter valid shift times and break duration.': {
    'en': 'Enter valid shift times and break duration.',
    'fr': 'Saisissez des heures de quart et une durée de pause valides.',
    'es': 'Introduce horas de turno y duración de pausa válidas.',
  },
  'Quitar excepción': {
    'en': 'Remove exception',
    'fr': 'Retirer l’exception',
    'es': 'Quitar excepción',
  },
  'month': {'en': 'month', 'fr': 'mois', 'es': 'mes'},
  'Active': {'en': 'Active', 'fr': 'Actif', 'es': 'Activo'},
  'Inactive': {'en': 'Inactive', 'fr': 'Inactif', 'es': 'Inactivo'},
  'Unlimited': {'en': 'Unlimited', 'fr': 'Illimité', 'es': 'Ilimitado'},
  'Not set': {'en': 'Not set', 'fr': 'Non défini', 'es': 'Sin definir'},
  'Clear date': {
    'en': 'Clear date',
    'fr': 'Effacer la date',
    'es': 'Borrar fecha',
  },
  'Organization': {
    'en': 'Organization',
    'fr': 'Organisation',
    'es': 'Organización',
  },
  'Owner': {'en': 'Owner', 'fr': 'Propriétaire', 'es': 'Owner'},
  'Owner account active': {
    'en': 'Owner account active',
    'fr': 'Compte du propriétaire actif',
    'es': 'Cuenta de Owner activa',
  },
  'No Owner account': {
    'en': 'No Owner account',
    'fr': 'Aucun compte propriétaire',
    'es': 'Sin cuenta de Owner',
  },
  'Owner invitation pending': {
    'en': 'Owner invitation pending',
    'fr': 'Invitation du propriétaire en attente',
    'es': 'Invitación al Owner pendiente',
  },
  'Plan': {'en': 'Plan', 'fr': 'Forfait', 'es': 'Plan'},
  'Locations': {'en': 'Locations', 'fr': 'Établissements', 'es': 'Sucursales'},
  'Active employees': {
    'en': 'Active employees',
    'fr': 'Employés actifs',
    'es': 'Empleados activos',
  },
  'Next payment due': {
    'en': 'Next payment due',
    'fr': 'Prochain paiement dû',
    'es': 'Próximo pago',
  },
  'Manage subscription': {
    'en': 'Manage subscription',
    'fr': 'Gérer l’abonnement',
    'es': 'Administrar suscripción',
  },
  'Resend Owner invitation': {
    'en': 'Resend Owner invitation',
    'fr': 'Renvoyer l’invitation du propriétaire',
    'es': 'Reenviar invitación al Owner',
  },
  'No active plan': {
    'en': 'No active plan',
    'fr': 'Aucun forfait actif',
    'es': 'Sin plan activo',
  },
  'Trial': {'en': 'Trial', 'fr': 'Essai', 'es': 'Prueba'},
  'Past due': {'en': 'Past due', 'fr': 'En retard', 'es': 'Vencida'},
  'Canceled': {'en': 'Canceled', 'fr': 'Annulé', 'es': 'Cancelada'},
  'No subscription': {
    'en': 'No subscription',
    'fr': 'Aucun abonnement',
    'es': 'Sin suscripción',
  },
  'Subscription status': {
    'en': 'Subscription status',
    'fr': 'Statut de l’abonnement',
    'es': 'Estado de suscripción',
  },
  'Save subscription': {
    'en': 'Save subscription',
    'fr': 'Enregistrer l’abonnement',
    'es': 'Guardar suscripción',
  },
  'Effective from': {
    'en': 'Effective from',
    'fr': 'En vigueur à partir du',
    'es': 'Vigente desde',
  },
  'Subscription ends': {
    'en': 'Subscription ends',
    'fr': 'Fin de l’abonnement',
    'es': 'Fin de suscripción',
  },
  'Last payment received': {
    'en': 'Last payment received',
    'fr': 'Dernier paiement reçu',
    'es': 'Último pago recibido',
  },
  'Organization name': {
    'en': 'Organization name',
    'fr': 'Nom de l’organisation',
    'es': 'Nombre de la organización',
  },
  'URL slug': {'en': 'URL slug', 'fr': 'Identifiant URL', 'es': 'Slug de URL'},
  'Owner email': {
    'en': 'Owner email',
    'fr': 'Courriel du propriétaire',
    'es': 'Correo del Owner',
  },
  'The Owner will receive a one-time invitation link.': {
    'en': 'The Owner will receive a one-time invitation link.',
    'fr': 'Le propriétaire recevra un lien d’invitation à usage unique.',
    'es': 'El Owner recibirá un enlace de invitación de un solo uso.',
  },
  'Enter an organization name.': {
    'en': 'Enter an organization name.',
    'fr': 'Entrez le nom de l’organisation.',
    'es': 'Introduce el nombre de la organización.',
  },
  'Use lowercase letters, numbers, and internal hyphens.': {
    'en': 'Use lowercase letters, numbers, and internal hyphens.',
    'fr':
        'Utilisez des minuscules, des chiffres et des traits d’union internes.',
    'es': 'Usa minúsculas, números y guiones internos.',
  },
  'Choose a plan.': {
    'en': 'Choose a plan.',
    'fr': 'Choisissez un forfait.',
    'es': 'Elige un plan.',
  },
  'Enter a valid email address.': {
    'en': 'Enter a valid email address.',
    'fr': 'Entrez une adresse courriel valide.',
    'es': 'Introduce un correo electrónico válido.',
  },
  'Create and invite Owner': {
    'en': 'Create and invite Owner',
    'fr': 'Créer et inviter le propriétaire',
    'es': 'Crear e invitar al Owner',
  },
  'Owner invitation': {
    'en': 'Owner invitation',
    'fr': 'Invitation du propriétaire',
    'es': 'Invitación al Owner',
  },
  'Set up your Owner account': {
    'en': 'Set up your Owner account',
    'fr': 'Configurez votre compte propriétaire',
    'es': 'Configura tu cuenta de Owner',
  },
  'Create a password with at least 12 characters.': {
    'en': 'Create a password with at least 12 characters.',
    'fr': 'Créez un mot de passe d’au moins 12 caractères.',
    'es': 'Crea una contraseña de al menos 12 caracteres.',
  },
  'New password': {
    'en': 'New password',
    'fr': 'Nouveau mot de passe',
    'es': 'Contraseña nueva',
  },
  'Confirm password': {
    'en': 'Confirm password',
    'fr': 'Confirmer le mot de passe',
    'es': 'Confirmar contraseña',
  },
  'Use at least 12 characters.': {
    'en': 'Use at least 12 characters.',
    'fr': 'Utilisez au moins 12 caractères.',
    'es': 'Usa al menos 12 caracteres.',
  },
  'Passwords do not match.': {
    'en': 'Passwords do not match.',
    'fr': 'Les mots de passe ne correspondent pas.',
    'es': 'Las contraseñas no coinciden.',
  },
  'Accept invitation': {
    'en': 'Accept invitation',
    'fr': 'Accepter l’invitation',
    'es': 'Aceptar invitación',
  },
  'Invitation accepted': {
    'en': 'Invitation accepted',
    'fr': 'Invitation acceptée',
    'es': 'Invitación aceptada',
  },
  'Your Owner account is ready. You can now sign in to the admin portal.': {
    'en':
        'Your Owner account is ready. You can now sign in to the admin portal.',
    'fr':
        'Votre compte propriétaire est prêt. Vous pouvez maintenant vous connecter au portail d’administration.',
    'es':
        'Tu cuenta de Owner está lista. Ahora puedes iniciar sesión en el portal de administración.',
  },
  'Continue to sign in': {
    'en': 'Continue to sign in',
    'fr': 'Continuer vers la connexion',
    'es': 'Continuar al inicio de sesión',
  },
  'Inicia sesión con tu cuenta de trabajo.': {
    'en': 'Sign in with your work account.',
    'fr': 'Connectez-vous avec votre compte professionnel.',
    'es': 'Inicia sesión con tu cuenta de trabajo.',
  },
  'Iniciar sesión': {
    'en': 'Sign in',
    'fr': 'Se connecter',
    'es': 'Iniciar sesión',
  },
  'Correo electrónico': {
    'en': 'Email address',
    'fr': 'Adresse courriel',
    'es': 'Correo electrónico',
  },
  'Contraseña': {'en': 'Password', 'fr': 'Mot de passe', 'es': 'Contraseña'},
  'Empleados': {'en': 'Employees', 'fr': 'Employés', 'es': 'Empleados'},
  'Sucursales': {'en': 'Locations', 'fr': 'Établissements', 'es': 'Sucursales'},
  'Turnos': {'en': 'Shifts', 'fr': 'Quarts de travail', 'es': 'Turnos'},
  'El GPS identifica la sucursal; cada empleado solo puede fichar en las asignadas.': {
    'en':
        'GPS identifies the location; employees can only clock in at assigned locations.',
    'fr':
        'Le GPS identifie l’établissement; chaque employé peut pointer uniquement aux établissements qui lui sont attribués.',
    'es':
        'El GPS identifica la sucursal; cada empleado solo puede fichar en las asignadas.',
  },
  'Todavía no hay sucursales': {
    'en': 'No locations yet',
    'fr': 'Aucun établissement pour le moment',
    'es': 'Todavía no hay sucursales',
  },
  'Un administrador debe crear la primera ubicación.': {
    'en': 'An administrator must create the first location.',
    'fr': 'Un administrateur doit créer le premier établissement.',
    'es': 'Un administrador debe crear la primera ubicación.',
  },
  'Registro de turnos': {
    'en': 'Shift log',
    'fr': 'Registre des quarts',
    'es': 'Registro de turnos',
  },
  'Las horas se muestran en la zona horaria de cada sucursal.': {
    'en': 'Times are shown in each location’s time zone.',
    'fr':
        'Les heures sont affichées dans le fuseau horaire de chaque établissement.',
    'es': 'Las horas se muestran en la zona horaria de cada sucursal.',
  },
  'Activa': {'en': 'Active', 'fr': 'Active', 'es': 'Activa'},
  'Inactiva': {'en': 'Inactive', 'fr': 'Inactive', 'es': 'Inactiva'},
  'Abierto': {'en': 'Open', 'fr': 'En cours', 'es': 'Abierto'},
  'Cerrado': {'en': 'Closed', 'fr': 'Terminé', 'es': 'Cerrado'},
  'Radio': {'en': 'Radius', 'fr': 'Rayon', 'es': 'Radio'},
  'Precisión máx.': {
    'en': 'Max. accuracy',
    'fr': 'Précision max.',
    'es': 'Precisión máx.',
  },
  'Ausencias': {'en': 'Time off', 'fr': 'Congés', 'es': 'Ausencias'},
  'Administrador': {
    'en': 'Administrator',
    'fr': 'Administrateur',
    'es': 'Administrador',
  },
  'Manager': {'en': 'Manager', 'fr': 'Gestionnaire', 'es': 'Manager'},
  'Actualizar': {'en': 'Refresh', 'fr': 'Actualiser', 'es': 'Actualizar'},
  'Cerrar sesión': {
    'en': 'Sign out',
    'fr': 'Se déconnecter',
    'es': 'Cerrar sesión',
  },
  'Equipo': {'en': 'Team', 'fr': 'Équipe', 'es': 'Equipo'},
  'Los códigos se muestran una sola vez al crearlos o restablecerlos.': {
    'en': 'Codes are shown only once when created or reset.',
    'fr':
        'Les codes ne sont affichés qu’une seule fois lors de leur création ou réinitialisation.',
    'es': 'Los códigos se muestran una sola vez al crearlos o restablecerlos.',
  },
  'Añadir empleado': {
    'en': 'Add employee',
    'fr': 'Ajouter un employé',
    'es': 'Añadir empleado',
  },
  'Todavía no hay empleados': {
    'en': 'No employees yet',
    'fr': 'Aucun employé pour le moment',
    'es': 'Todavía no hay empleados',
  },
  'Añade un empleado y asígnalo a una o más sucursales.': {
    'en': 'Add an employee and assign them to one or more locations.',
    'fr': 'Ajoutez un employé et attribuez-lui un ou plusieurs établissements.',
    'es': 'Añade un empleado y asígnalo a una o más sucursales.',
  },
  'Empleados activos': {
    'en': 'Active employees',
    'fr': 'Employés actifs',
    'es': 'Empleados activos',
  },
  'Turnos abiertos': {
    'en': 'Open shifts',
    'fr': 'Quarts en cours',
    'es': 'Turnos abiertos',
  },
  'Sucursales activas': {
    'en': 'Active locations',
    'fr': 'Établissements actifs',
    'es': 'Sucursales activas',
  },
  'Pago privado': {
    'en': 'Pay is private',
    'fr': 'Rémunération privée',
    'es': 'Pago privado',
  },
  'Pago sin configurar': {
    'en': 'Pay not configured',
    'fr': 'Rémunération non configurée',
    'es': 'Pago sin configurar',
  },
  'Activo': {'en': 'Active', 'fr': 'Actif', 'es': 'Activo'},
  'Inactivo': {'en': 'Inactive', 'fr': 'Inactif', 'es': 'Inactivo'},
  'Turno abierto': {
    'en': 'Open shift',
    'fr': 'Quart en cours',
    'es': 'Turno abierto',
  },
  'Sin acceso al portal': {
    'en': 'No portal access',
    'fr': 'Aucun accès au portail',
    'es': 'Sin acceso al portal',
  },
  'Acciones': {'en': 'Actions', 'fr': 'Actions', 'es': 'Acciones'},
  'Editar sucursales': {
    'en': 'Edit locations',
    'fr': 'Modifier les établissements',
    'es': 'Editar sucursales',
  },
  'Editar perfil, pago y horario': {
    'en': 'Edit profile, pay and schedule',
    'fr': 'Modifier le profil, la rémunération et l’horaire',
    'es': 'Editar perfil, pago y horario',
  },
  'Programar turno especial': {
    'en': 'Schedule special shift',
    'fr': 'Planifier un quart spécial',
    'es': 'Programar turno especial',
  },
  'Cancelar turno especial': {
    'en': 'Cancel special shift',
    'fr': 'Annuler le quart spécial',
    'es': 'Cancelar turno especial',
  },
  'Importar historial de nómina': {
    'en': 'Import payroll history',
    'fr': 'Importer l’historique de paie',
    'es': 'Importar historial de nómina',
  },
  'Restablecer código': {
    'en': 'Reset clock-in code',
    'fr': 'Réinitialiser le code de pointage',
    'es': 'Restablecer código',
  },
  'Crear acceso al portal': {
    'en': 'Create portal access',
    'fr': 'Créer un accès au portail',
    'es': 'Crear acceso al portal',
  },
  'Restablecer acceso al portal': {
    'en': 'Reset portal access',
    'fr': 'Réinitialiser l’accès au portail',
    'es': 'Restablecer acceso al portal',
  },
  'Sucursales creadas.': {
    'en': 'Location created.',
    'fr': 'Établissement créé.',
    'es': 'Sucursal creada.',
  },
  'Sucursal creada.': {
    'en': 'Location created.',
    'fr': 'Établissement créé.',
    'es': 'Sucursal creada.',
  },
  'Sucursal actualizada.': {
    'en': 'Location updated.',
    'fr': 'Établissement mis à jour.',
    'es': 'Sucursal actualizada.',
  },
  'Primero crea y activa una sucursal.': {
    'en': 'Create and activate a location first.',
    'fr': 'Créez et activez d’abord un établissement.',
    'es': 'Primero crea y activa una sucursal.',
  },
  'Empleado creado': {
    'en': 'Employee created',
    'fr': 'Employé créé',
    'es': 'Empleado creado',
  },
  'Nuevo código': {
    'en': 'New code',
    'fr': 'Nouveau code',
    'es': 'Nuevo código',
  },
  'Restablecer contraseña del portal': {
    'en': 'Reset portal password',
    'fr': 'Réinitialiser le mot de passe du portail',
    'es': 'Restablecer contraseña del portal',
  },
  'Generar contraseña temporal': {
    'en': 'Generate temporary password',
    'fr': 'Générer un mot de passe temporaire',
    'es': 'Generar contraseña temporal',
  },
  'Acceso restablecido': {
    'en': 'Access reset',
    'fr': 'Accès réinitialisé',
    'es': 'Acceso restablecido',
  },
  'Contraseña temporal': {
    'en': 'Temporary password',
    'fr': 'Mot de passe temporaire',
    'es': 'Contraseña temporal',
  },
  'Acceso al portal creado': {
    'en': 'Portal access created',
    'fr': 'Accès au portail créé',
    'es': 'Acceso al portal creado',
  },
  'Solicitud aprobada.': {
    'en': 'Request approved.',
    'fr': 'Demande approuvée.',
    'es': 'Solicitud aprobada.',
  },
  'Solicitud rechazada.': {
    'en': 'Request declined.',
    'fr': 'Demande refusée.',
    'es': 'Solicitud rechazada.',
  },
  'Desactivar empleado': {
    'en': 'Deactivate employee',
    'fr': 'Désactiver l’employé',
    'es': 'Desactivar empleado',
  },
  'Activar empleado': {
    'en': 'Activate employee',
    'fr': 'Activer l’employé',
    'es': 'Activar empleado',
  },
  'Desactivar': {'en': 'Deactivate', 'fr': 'Désactiver', 'es': 'Desactivar'},
  'Activar': {'en': 'Activate', 'fr': 'Activer', 'es': 'Activar'},
  'Empleado desactivado.': {
    'en': 'Employee deactivated.',
    'fr': 'Employé désactivé.',
    'es': 'Empleado desactivado.',
  },
  'Empleado activado.': {
    'en': 'Employee activated.',
    'fr': 'Employé activé.',
    'es': 'Empleado activado.',
  },
  'Sucursales del empleado actualizadas.': {
    'en': 'Employee locations updated.',
    'fr': 'Établissements de l’employé mis à jour.',
    'es': 'Sucursales del empleado actualizadas.',
  },
  'Perfil, compensación y horario actualizados.': {
    'en': 'Profile, compensation and schedule updated.',
    'fr': 'Profil, rémunération et horaire mis à jour.',
    'es': 'Perfil, compensación y horario actualizados.',
  },
  'No se encontraron filas de historial válidas.': {
    'en': 'No valid history rows were found.',
    'fr': 'Aucune ligne d’historique valide trouvée.',
    'es': 'No se encontraron filas de historial válidas.',
  },
  'Cada fila CSV debe tener 5 columnas: inicio, fin, salario regular, vacaciones y días pagados.': {
    'en':
        'Each CSV row needs 5 columns: start, end, regular wages, vacation pay and paid days.',
    'fr':
        'Chaque ligne CSV doit contenir 5 colonnes : début, fin, salaire régulier, indemnité de vacances et jours payés.',
    'es':
        'Cada fila CSV debe tener 5 columnas: inicio, fin, salario regular, vacaciones y días pagados.',
  },
  'Los importes y días del CSV deben ser números.': {
    'en': 'CSV amounts and days must be numeric.',
    'fr': 'Les montants et les jours du CSV doivent être numériques.',
    'es': 'Los importes y días del CSV deben ser números.',
  },
  'Asigna al empleado a una sucursal activa primero.': {
    'en': 'Assign the employee to an active location first.',
    'fr': 'Attribuez d’abord l’employé à un établissement actif.',
    'es': 'Asigna al empleado a una sucursal activa primero.',
  },
  'Turno especial programado.': {
    'en': 'Special shift scheduled.',
    'fr': 'Quart spécial planifié.',
    'es': 'Turno especial programado.',
  },
  'El turno especial seleccionado dejará de aparecer en el calendario.': {
    'en': 'The selected special shift will no longer appear on the calendar.',
    'fr': 'Le quart spécial sélectionné n’apparaîtra plus au calendrier.',
    'es': 'El turno especial seleccionado dejará de aparecer en el calendario.',
  },
  'Cancelar turno': {
    'en': 'Cancel shift',
    'fr': 'Annuler le quart',
    'es': 'Cancelar turno',
  },
  'Turno especial cancelado.': {
    'en': 'Special shift cancelled.',
    'fr': 'Quart spécial annulé.',
    'es': 'Turno especial cancelado.',
  },
  'Turno corregido y cambio registrado en la auditoría.': {
    'en': 'Shift corrected and change recorded in the audit history.',
    'fr': 'Quart corrigé et modification inscrite au journal d’audit.',
    'es': 'Turno corregido y cambio registrado en la auditoría.',
  },
  'Historial de correcciones': {
    'en': 'Correction history',
    'fr': 'Historique des corrections',
    'es': 'Historial de correcciones',
  },
  'Este turno todavía no tiene correcciones.': {
    'en': 'This shift has no corrections yet.',
    'fr': 'Ce quart n’a pas encore de corrections.',
    'es': 'Este turno todavía no tiene correcciones.',
  },
  'Cerrar': {'en': 'Close', 'fr': 'Fermer', 'es': 'Cerrar'},
  'Este código solo se muestra ahora. Compártelo con el empleado de forma segura.': {
    'en': 'This code is shown only once. Share it securely with the employee.',
    'fr':
        'Ce code n’est affiché qu’une seule fois. Communiquez-le à l’employé de façon sécuritaire.',
    'es':
        'Este código solo se muestra ahora. Compártelo con el empleado de forma segura.',
  },
  'Código de empleado': {
    'en': 'Employee code',
    'fr': 'Code d’employé',
    'es': 'Código de empleado',
  },
  'Código copiado.': {
    'en': 'Code copied.',
    'fr': 'Code copié.',
    'es': 'Código copiado.',
  },
  'Copiar': {'en': 'Copy', 'fr': 'Copier', 'es': 'Copiar'},
  'Listo': {'en': 'Done', 'fr': 'Terminé', 'es': 'Listo'},
  'Cancelar': {'en': 'Cancel', 'fr': 'Annuler', 'es': 'Cancelar'},
  'No hay turnos especiales programados.': {
    'en': 'No special shifts scheduled.',
    'fr': 'Aucun quart spécial planifié.',
    'es': 'No hay turnos especiales programados.',
  },
  'Guardar': {'en': 'Save', 'fr': 'Enregistrer', 'es': 'Guardar'},
  'Horario semanal recurrente': {
    'en': 'Recurring weekly schedule',
    'fr': 'Horaire hebdomadaire récurrent',
    'es': 'Horario semanal recurrente',
  },
  'Lun–Vie 9–5': {
    'en': 'Mon–Fri 9–5',
    'fr': 'Lun–Ven 9–17',
    'es': 'Lun–Vie 9–5',
  },
  'Importar nómina histórica': {
    'en': 'Import payroll history',
    'fr': 'Importer l’historique de paie',
    'es': 'Importar nómina histórica',
  },
  'CSV de historial': {
    'en': 'Payroll history CSV',
    'fr': 'Fichier CSV de l’historique de paie',
    'es': 'CSV de historial',
  },
  'Programar': {'en': 'Schedule', 'fr': 'Planifier', 'es': 'Programar'},
  'Nueva sucursal': {
    'en': 'New location',
    'fr': 'Nouvel établissement',
    'es': 'Nueva sucursal',
  },
  'Editar sucursal': {
    'en': 'Edit location',
    'fr': 'Modifier l’établissement',
    'es': 'Editar sucursal',
  },
  'Nombre': {'en': 'Name', 'fr': 'Nom', 'es': 'Nombre'},
  'Dirección': {'en': 'Address', 'fr': 'Adresse', 'es': 'Dirección'},
  'Ciudad': {'en': 'City', 'fr': 'Ville', 'es': 'Ciudad'},
  'Provincia': {'en': 'Province', 'fr': 'Province', 'es': 'Provincia'},
  'País': {'en': 'Country', 'fr': 'Pays', 'es': 'País'},
  'Código postal': {
    'en': 'Postal code',
    'fr': 'Code postal',
    'es': 'Código postal',
  },
  'Buscando dirección automáticamente...': {
    'en': 'Finding address automatically...',
    'fr': 'Recherche automatique de l’adresse...',
    'es': 'Buscando dirección automáticamente...',
  },
  'Zona horaria': {
    'en': 'Time zone',
    'fr': 'Fuseau horaire',
    'es': 'Zona horaria',
  },
  'Zona sugerida por provincia; comprueba y corrige si es necesario.': {
    'en': 'Suggested from province; check and correct if needed.',
    'fr': 'Suggéré selon la province; vérifiez et corrigez au besoin.',
    'es': 'Zona sugerida por provincia; comprueba y corrige si es necesario.',
  },
  'Attendance may have been recorded. Ask a manager to check your shift before trying again.': {
    'en':
        'Attendance may have been recorded. Ask a manager to check your shift before trying again.',
    'fr':
        'La présence a peut-être été enregistrée. Demandez à un responsable de vérifier votre quart avant de réessayer.',
    'es':
        'Es posible que se haya registrado la asistencia. Pide a un encargado que verifique tu turno antes de reintentar.',
  },
  'Obtener coordenadas': {
    'en': 'Find coordinates',
    'fr': 'Obtenir les coordonnées',
    'es': 'Obtener coordenadas',
  },
  'Geocerca: radio de 500 m · precisión máxima de 100 m': {
    'en': 'Geofence: 500 m radius · 100 m maximum accuracy',
    'fr': 'Géorepérage : rayon de 500 m · précision maximale de 100 m',
    'es': 'Geocerca: radio de 500 m · precisión máxima de 100 m',
  },
  'Búsqueda de direcciones con OpenStreetMap.': {
    'en': 'Address search powered by OpenStreetMap.',
    'fr': 'Recherche d’adresses avec OpenStreetMap.',
    'es': 'Búsqueda de direcciones con OpenStreetMap.',
  },
  'Ontario': {'en': 'Ontario', 'fr': 'Ontario', 'es': 'Ontario'},
  'Quebec': {'en': 'Quebec', 'fr': 'Québec', 'es': 'Quebec'},
  'British Columbia': {
    'en': 'British Columbia',
    'fr': 'Colombie-Britannique',
    'es': 'British Columbia',
  },
  'Alberta': {'en': 'Alberta', 'fr': 'Alberta', 'es': 'Alberta'},
  'Manitoba': {'en': 'Manitoba', 'fr': 'Manitoba', 'es': 'Manitoba'},
  'Saskatchewan': {
    'en': 'Saskatchewan',
    'fr': 'Saskatchewan',
    'es': 'Saskatchewan',
  },
  'Nova Scotia': {
    'en': 'Nova Scotia',
    'fr': 'Nouvelle-Écosse',
    'es': 'Nova Scotia',
  },
  'New Brunswick': {
    'en': 'New Brunswick',
    'fr': 'Nouveau-Brunswick',
    'es': 'New Brunswick',
  },
  'Prince Edward Island': {
    'en': 'Prince Edward Island',
    'fr': 'Île-du-Prince-Édouard',
    'es': 'Prince Edward Island',
  },
  'Newfoundland and Labrador': {
    'en': 'Newfoundland and Labrador',
    'fr': 'Terre-Neuve-et-Labrador',
    'es': 'Newfoundland and Labrador',
  },
  'Northwest Territories': {
    'en': 'Northwest Territories',
    'fr': 'Territoires du Nord-Ouest',
    'es': 'Northwest Territories',
  },
  'Nunavut': {'en': 'Nunavut', 'fr': 'Nunavut', 'es': 'Nunavut'},
  'Yukon': {'en': 'Yukon', 'fr': 'Yukon', 'es': 'Yukon'},
  'Federal': {'en': 'Federal', 'fr': 'Fédéral', 'es': 'Federal'},
  'Good Friday': {
    'en': 'Good Friday',
    'fr': 'Vendredi saint',
    'es': 'Good Friday',
  },
  'Easter Monday': {
    'en': 'Easter Monday',
    'fr': 'Lundi de Pâques',
    'es': 'Easter Monday',
  },
  'Sucursal activa': {
    'en': 'Active location',
    'fr': 'Établissement actif',
    'es': 'Sucursal activa',
  },
  'Perfil': {'en': 'Profile', 'fr': 'Profil', 'es': 'Perfil'},
  'Nombre completo': {
    'en': 'Full name',
    'fr': 'Nom complet',
    'es': 'Nombre completo',
  },
  'Correo del portal del empleado': {
    'en': 'Employee portal email',
    'fr': 'Courriel du portail employé',
    'es': 'Correo del portal del empleado',
  },
  'Crea o restablece el acceso desde las acciones del empleado.': {
    'en': 'Create or reset portal access from the employee actions menu.',
    'fr':
        'Créez ou réinitialisez l’accès dans le menu des actions de l’employé.',
    'es': 'Crea o restablece el acceso desde las acciones del empleado.',
  },
  'Sucursales asignadas': {
    'en': 'Assigned locations',
    'fr': 'Établissements attribués',
    'es': 'Sucursales asignadas',
  },
  'Compensación bruta (CAD)': {
    'en': 'Gross compensation (CAD)',
    'fr': 'Rémunération brute (CAD)',
    'es': 'Compensación bruta (CAD)',
  },
  'Modalidad': {
    'en': 'Pay type',
    'fr': 'Type de rémunération',
    'es': 'Modalidad',
  },
  'Por hora': {'en': 'Hourly', 'fr': 'À l’heure', 'es': 'Por hora'},
  'Salario anual': {
    'en': 'Annual salary',
    'fr': 'Salaire annuel',
    'es': 'Salario anual',
  },
  'Tarifa bruta / hora': {
    'en': 'Gross hourly rate',
    'fr': 'Taux horaire brut',
    'es': 'Tarifa bruta / hora',
  },
  'Salario bruto / año': {
    'en': 'Gross annual salary',
    'fr': 'Salaire annuel brut',
    'es': 'Salario bruto / año',
  },
  'Horas semanales': {
    'en': 'Weekly hours',
    'fr': 'Heures par semaine',
    'es': 'Horas semanales',
  },
  'Vacaciones (%)': {
    'en': 'Vacation pay (%)',
    'fr': 'Indemnité de vacances (%)',
    'es': 'Vacaciones (%)',
  },
  'Pago si trabaja en feriado': {
    'en': 'Pay when working on a holiday',
    'fr': 'Rémunération lors du travail un jour férié',
    'es': 'Pago si trabaja en feriado',
  },
  'Usar opción legal predeterminada': {
    'en': 'Use jurisdiction default',
    'fr': 'Utiliser l’option légale par défaut',
    'es': 'Usar opción legal predeterminada',
  },
  'Prima en efectivo': {
    'en': 'Cash premium',
    'fr': 'Prime en argent',
    'es': 'Prima en efectivo',
  },
  'Día sustituto pagado': {
    'en': 'Paid substitute day',
    'fr': 'Congé payé de remplacement',
    'es': 'Día sustituto pagado',
  },
  'Existe el acuerdo escrito/electrónico requerido cuando aplica': {
    'en': 'Required written/electronic agreement is in place where applicable',
    'fr': 'L’accord écrit ou électronique requis est en place, le cas échéant',
    'es': 'Existe el acuerdo escrito/electrónico requerido cuando aplica',
  },
  'Referencia/nota del acuerdo (opcional)': {
    'en': 'Agreement reference/note (optional)',
    'fr': 'Référence/note de l’accord (facultatif)',
    'es': 'Referencia/nota del acuerdo (opcional)',
  },
  'Sucursal': {'en': 'Location', 'fr': 'Établissement', 'es': 'Sucursal'},
  'Inicio': {'en': 'Start', 'fr': 'Début', 'es': 'Inicio'},
  'Descanso min': {
    'en': 'Break (min)',
    'fr': 'Pause (min)',
    'es': 'Descanso min',
  },
  'Guardar cambios': {
    'en': 'Save changes',
    'fr': 'Enregistrer les modifications',
    'es': 'Guardar cambios',
  },
  'Escribe el nombre del empleado.': {
    'en': 'Enter the employee name.',
    'fr': 'Saisissez le nom de l’employé.',
    'es': 'Escribe el nombre del empleado.',
  },
  'Asigna al empleado a una o más sucursales.': {
    'en': 'Assign the employee to one or more locations.',
    'fr': 'Attribuez l’employé à un ou plusieurs établissements.',
    'es': 'Asigna al empleado a una o más sucursales.',
  },
  'Empleado ·': {'en': 'Employee ·', 'fr': 'Employé ·', 'es': 'Empleado ·'},
  'Nueva solicitud': {
    'en': 'New request',
    'fr': 'Nouvelle demande',
    'es': 'Nueva solicitud',
  },
  'Todas las sucursales': {
    'en': 'All locations',
    'fr': 'Tous les établissements',
    'es': 'Todas las sucursales',
  },
  'Estado': {'en': 'Status', 'fr': 'Statut', 'es': 'Estado'},
  'Abiertos': {'en': 'Open', 'fr': 'En cours', 'es': 'Abiertos'},
  'Cerrados': {'en': 'Closed', 'fr': 'Terminés', 'es': 'Cerrados'},
  'No hay turnos para mostrar': {
    'en': 'No shifts to show',
    'fr': 'Aucun quart à afficher',
    'es': 'No hay turnos para mostrar',
  },
  'Prueba otro filtro o actualiza la lista.': {
    'en': 'Try another filter or refresh the list.',
    'fr': 'Essayez un autre filtre ou actualisez la liste.',
    'es': 'Prueba otro filtro o actualiza la lista.',
  },
  'Corregir turno': {
    'en': 'Correct shift',
    'fr': 'Corriger le quart',
    'es': 'Corregir turno',
  },
  'Ver auditoría': {
    'en': 'View audit history',
    'fr': 'Voir le journal d’audit',
    'es': 'Ver auditoría',
  },
  'Entrada': {'en': 'Clock-in', 'fr': 'Entrée', 'es': 'Entrada'},
  'Salida': {'en': 'Clock-out', 'fr': 'Sortie', 'es': 'Salida'},
  'Horas': {'en': 'Hours', 'fr': 'Heures', 'es': 'Horas'},
  'Turno en curso': {
    'en': 'In progress',
    'fr': 'En cours',
    'es': 'Turno en curso',
  },
  'Solicitudes de ausencia': {
    'en': 'Time-off requests',
    'fr': 'Demandes de congé',
    'es': 'Solicitudes de ausencia',
  },
  'Revisa vacaciones y otras ausencias de tus sucursales asignadas.': {
    'en': 'Review vacation and other time off for your assigned locations.',
    'fr':
        'Examinez les vacances et autres congés de vos établissements attribués.',
    'es': 'Revisa vacaciones y otras ausencias de tus sucursales asignadas.',
  },
  'Estado de solicitud': {
    'en': 'Request status',
    'fr': 'Statut de la demande',
    'es': 'Estado de solicitud',
  },
  'Pendientes': {'en': 'Pending', 'fr': 'En attente', 'es': 'Pendientes'},
  'Aprobadas': {'en': 'Approved', 'fr': 'Approuvées', 'es': 'Aprobadas'},
  'Rechazadas': {'en': 'Declined', 'fr': 'Refusées', 'es': 'Rechazadas'},
  'Todas': {'en': 'All', 'fr': 'Toutes', 'es': 'Todas'},
  'No hay solicitudes en esta vista': {
    'en': 'No requests in this view',
    'fr': 'Aucune demande dans cette vue',
    'es': 'No hay solicitudes en esta vista',
  },
  'Actualiza la lista o cambia el filtro de estado.': {
    'en': 'Refresh the list or change the status filter.',
    'fr': 'Actualisez la liste ou modifiez le filtre de statut.',
    'es': 'Actualiza la lista o cambia el filtro de estado.',
  },
  'Fechas': {'en': 'Dates', 'fr': 'Dates', 'es': 'Fechas'},
  'Horario': {'en': 'Schedule', 'fr': 'Horaire', 'es': 'Horario'},
  'Aprobada': {'en': 'Approved', 'fr': 'Approuvée', 'es': 'Aprobada'},
  'Rechazada': {'en': 'Declined', 'fr': 'Refusée', 'es': 'Rechazada'},
  'Retirada': {'en': 'Withdrawn', 'fr': 'Retirée', 'es': 'Retirada'},
  'Pendiente': {'en': 'Pending', 'fr': 'En attente', 'es': 'Pendiente'},
  'Vacaciones': {'en': 'Vacation', 'fr': 'Vacances', 'es': 'Vacaciones'},
  'Enfermedad': {
    'en': 'Sick leave',
    'fr': 'Congé de maladie',
    'es': 'Enfermedad',
  },
  'Otra ausencia': {
    'en': 'Other time off',
    'fr': 'Autre congé',
    'es': 'Otra ausencia',
  },
  'Día completo': {
    'en': 'Full day',
    'fr': 'Journée complète',
    'es': 'Día completo',
  },
  'Aprobar': {'en': 'Approve', 'fr': 'Approuver', 'es': 'Aprobar'},
  'Rechazar': {'en': 'Decline', 'fr': 'Refuser', 'es': 'Rechazar'},
  'Revisa las fechas seleccionadas.': {
    'en': 'Review the selected dates.',
    'fr': 'Vérifiez les dates sélectionnées.',
    'es': 'Revisa las fechas seleccionadas.',
  },
  'El empleado debe tener al menos una sucursal.': {
    'en': 'The employee must have at least one location.',
    'fr': 'L’employé doit avoir au moins un établissement.',
    'es': 'El empleado debe tener al menos una sucursal.',
  },
  'El código actual de ': {
    'en': 'The current code for ',
    'fr': 'Le code actuel de ',
    'es': 'El código actual de ',
  },
  'Welcome to work.': {
    'en': 'Welcome to work.',
    'fr': 'Bienvenue au travail.',
    'es': 'Bienvenido al trabajo.',
  },
  'Enter your 6-digit employee code to clock in or out.': {
    'en': 'Enter your 6-digit employee code to clock in or out.',
    'fr':
        'Saisissez votre code d’employé à 6 chiffres pour pointer votre arrivée ou votre départ.',
    'es':
        'Ingresa tu código de empleado de 6 dígitos para registrar entrada o salida.',
  },
  'Employee code': {
    'en': 'Employee code',
    'fr': 'Code d’employé',
    'es': 'Código de empleado',
  },
  'Your code stays private on this screen.': {
    'en': 'Your code stays private on this screen.',
    'fr': 'Votre code reste privé sur cet écran.',
    'es': 'Tu código se mantiene privado en esta pantalla.',
  },
  'Checking your location…': {
    'en': 'Checking your location…',
    'fr': 'Vérification de votre emplacement…',
    'es': 'Verificando tu ubicación…',
  },
  'Recording your attendance…': {
    'en': 'Recording your attendance…',
    'fr': 'Enregistrement de votre présence…',
    'es': 'Registrando tu asistencia…',
  },
  'Clock-in recorded': {
    'en': 'Clock-in recorded',
    'fr': 'Arrivée enregistrée',
    'es': 'Entrada registrada',
  },
  'Clock-out recorded': {
    'en': 'Clock-out recorded',
    'fr': 'Départ enregistré',
    'es': 'Salida registrada',
  },
  'Confirm': {'en': 'Confirm', 'fr': 'Confirmer', 'es': 'Confirmar'},
  'Please wait': {
    'en': 'Please wait',
    'fr': 'Veuillez patienter',
    'es': 'Espera un momento',
  },
  'API address not configured. See the setup guide before recording shifts.': {
    'en':
        'API address not configured. See the setup guide before recording shifts.',
    'fr':
        'Adresse de l’API non configurée. Consultez le guide avant d’enregistrer des quarts.',
    'es':
        'La dirección de la API no está configurada. Consulta la guía antes de registrar turnos.',
  },
  'The email or password is incorrect.': {
    'en': 'The email or password is incorrect.',
    'fr': 'Le courriel ou le mot de passe est incorrect.',
    'es': 'El correo o la contraseña no son correctos.',
  },
  'Sign in to continue.': {
    'en': 'Sign in to continue.',
    'fr': 'Connectez-vous pour continuer.',
    'es': 'Inicia sesión para continuar.',
  },
  'Your session expired. Sign in again.': {
    'en': 'Your session expired. Sign in again.',
    'fr': 'Votre session a expiré. Reconnectez-vous.',
    'es': 'Tu sesión venció. Inicia sesión de nuevo.',
  },
  'The request could not be completed. Try again later.': {
    'en': 'The request could not be completed. Try again later.',
    'fr': 'La demande n’a pas pu être traitée. Réessayez plus tard.',
    'es': 'No se pudo completar la solicitud. Inténtalo más tarde.',
  },
  'Your current password is incorrect or the new password does not meet the requirements.': {
    'en':
        'Your current password is incorrect or the new password does not meet the requirements.',
    'fr':
        'Le mot de passe actuel est incorrect ou le nouveau ne respecte pas les exigences.',
    'es':
        'La contraseña actual no es correcta o la nueva no cumple los requisitos.',
  },
  'Choose a password different from your current one.': {
    'en': 'Choose a password different from your current one.',
    'fr': 'Choisissez un mot de passe différent de l’actuel.',
    'es': 'Elige una contraseña diferente a la actual.',
  },
  'This request overlaps another pending or approved absence.': {
    'en': 'This request overlaps another pending or approved absence.',
    'fr': 'Cette demande chevauche une autre absence en attente ou approuvée.',
    'es': 'La solicitud se superpone con otra ausencia pendiente o aprobada.',
  },
  'Only pending requests can be withdrawn.': {
    'en': 'Only pending requests can be withdrawn.',
    'fr': 'Seules les demandes en attente peuvent être retirées.',
    'es': 'Solo se pueden retirar solicitudes pendientes.',
  },
  'Review the selected dates.': {
    'en': 'Review the selected dates.',
    'fr': 'Vérifiez les dates sélectionnées.',
    'es': 'Revisa las fechas seleccionadas.',
  },
  'The end date cannot be before the start date.': {
    'en': 'The end date cannot be before the start date.',
    'fr': 'La date de fin ne peut pas précéder la date de début.',
    'es': 'La fecha final no puede ser anterior a la fecha inicial.',
  },
  'Vacation and other time off must start today or later.': {
    'en': 'Vacation and other time off must start today or later.',
    'fr':
        'Les vacances et autres congés doivent commencer aujourd’hui ou plus tard.',
    'es': 'Las vacaciones y otras ausencias deben comenzar hoy o en el futuro.',
  },
  'Review the start and end times.': {
    'en': 'Review the start and end times.',
    'fr': 'Vérifiez les heures de début et de fin.',
    'es': 'Revisa las horas de inicio y fin.',
  },
  'A partial-day request must be for a single date.': {
    'en': 'A partial-day request must be for a single date.',
    'fr': 'Une demande partielle doit porter sur une seule date.',
    'es': 'Una solicitud parcial debe corresponder a una sola fecha.',
  },
  'Choose one of your assigned active locations.': {
    'en': 'Choose one of your assigned active locations.',
    'fr': 'Choisissez l’un de vos établissements actifs attribués.',
    'es': 'Selecciona una de tus sucursales activas asignadas.',
  },
  'Too many attempts. Wait a moment and try again.': {
    'en': 'Too many attempts. Wait a moment and try again.',
    'fr': 'Trop de tentatives. Attendez un moment puis réessayez.',
    'es': 'Hubo demasiados intentos. Espera un momento y vuelve a probar.',
  },
  'Password updated.': {
    'en': 'Password updated.',
    'fr': 'Mot de passe mis à jour.',
    'es': 'Contraseña actualizada.',
  },
  'Your account has no active work location. Contact your administrator.': {
    'en':
        'Your account has no active work location. Contact your administrator.',
    'fr':
        'Aucun établissement actif n’est attribué à votre compte. Contactez votre administrateur.',
    'es':
        'Tu cuenta no tiene una sucursal activa asignada. Contacta a tu administrador.',
  },
  'Request sent for review.': {
    'en': 'Request sent for review.',
    'fr': 'Demande envoyée pour examen.',
    'es': 'Solicitud enviada para revisión.',
  },
  'Withdraw request': {
    'en': 'Withdraw request',
    'fr': 'Retirer la demande',
    'es': 'Retirar solicitud',
  },
  'Do you want to withdraw this pending request?': {
    'en': 'Do you want to withdraw this pending request?',
    'fr': 'Voulez-vous retirer cette demande en attente?',
    'es': '¿Quieres retirar esta solicitud pendiente?',
  },
  'Keep request': {
    'en': 'Keep request',
    'fr': 'Conserver la demande',
    'es': 'Volver',
  },
  'Request withdrawn.': {
    'en': 'Request withdrawn.',
    'fr': 'Demande retirée.',
    'es': 'Solicitud retirada.',
  },
  'The API address is not configured.': {
    'en': 'The API address is not configured.',
    'fr': 'L’adresse de l’API n’est pas configurée.',
    'es': 'La dirección del API no está configurada.',
  },
  'Your work, in one place.': {
    'en': 'Your work, in one place.',
    'fr': 'Votre travail, au même endroit.',
    'es': 'Tu trabajo, en un solo lugar.',
  },
  'Review your shifts and hours, and send time-off requests securely.': {
    'en': 'Review your shifts and hours, and send time-off requests securely.',
    'fr':
        'Consultez vos quarts et vos heures, et envoyez vos demandes de congé en toute sécurité.',
    'es':
        'Consulta tus turnos, revisa tus horas y envía solicitudes de ausencia de forma segura.',
  },
  'Private and secure access': {
    'en': 'Private and secure access',
    'fr': 'Accès privé et sécurisé',
    'es': 'Acceso personal y protegido',
  },
  'Welcome back': {
    'en': 'Welcome back',
    'fr': 'Bon retour',
    'es': 'Bienvenido de nuevo',
  },
  'Sign in with the account provided by your company.': {
    'en': 'Sign in with the account provided by your company.',
    'fr': 'Connectez-vous avec le compte fourni par votre entreprise.',
    'es': 'Inicia sesión con la cuenta que te proporcionó tu empresa.',
  },
  'Email address': {
    'en': 'Email address',
    'fr': 'Adresse courriel',
    'es': 'Correo electrónico',
  },
  'Having trouble signing in? Contact your administrator to reset access.': {
    'en':
        'Having trouble signing in? Contact your administrator to reset access.',
    'fr':
        'Vous n’arrivez pas à vous connecter? Contactez votre administrateur pour réinitialiser votre accès.',
    'es':
        '¿No puedes entrar? Contacta a tu administrador para restablecer el acceso.',
  },
  'Create your personal password': {
    'en': 'Create your personal password',
    'fr': 'Créez votre mot de passe personnel',
    'es': 'Crea tu contraseña personal',
  },
  'For your security, change the temporary password before continuing.': {
    'en': 'For your security, change the temporary password before continuing.',
    'fr':
        'Pour votre sécurité, modifiez le mot de passe temporaire avant de continuer.',
    'es': 'Por seguridad, cambia la contraseña temporal antes de continuar.',
  },
  'Change password': {
    'en': 'Change password',
    'fr': 'Modifier le mot de passe',
    'es': 'Cambiar contraseña',
  },
  'Overview': {'en': 'Overview', 'fr': 'Aperçu', 'es': 'Resumen'},
  'Calendar': {'en': 'Calendar', 'fr': 'Calendrier', 'es': 'Calendario'},
  'My shifts': {'en': 'My shifts', 'fr': 'Mes quarts', 'es': 'Mis turnos'},
  'Time off': {'en': 'Time off', 'fr': 'Congés', 'es': 'Ausencias'},
  'Shifts': {'en': 'Shifts', 'fr': 'Quarts', 'es': 'Turnos'},
  'Your personal work space': {
    'en': 'Your personal work space',
    'fr': 'Votre espace de travail personnel',
    'es': 'Tu espacio personal de trabajo',
  },
  'Recorded shifts': {
    'en': 'Recorded shifts',
    'fr': 'Quarts enregistrés',
    'es': 'Turnos registrados',
  },
  'Latest 100 records': {
    'en': 'Latest 100 records',
    'fr': '100 derniers enregistrements',
    'es': 'Últimos 100 registros',
  },
  'Hours in this list': {
    'en': 'Hours in this list',
    'fr': 'Heures dans cette liste',
    'es': 'Horas en la lista',
  },
  'Recorded hours': {
    'en': 'Recorded hours',
    'fr': 'Heures enregistrées',
    'es': 'Horas registradas',
  },
  'Pending requests': {
    'en': 'Pending requests',
    'fr': 'Demandes en attente',
    'es': 'Solicitudes pendientes',
  },
  'Awaiting review': {
    'en': 'Awaiting review',
    'fr': 'En attente d’examen',
    'es': 'En revisión',
  },
  'Upcoming shifts': {
    'en': 'Upcoming shifts',
    'fr': 'Quarts à venir',
    'es': 'Próximos turnos',
  },
  'Review upcoming scheduled shifts and public holidays.': {
    'en': 'Review upcoming scheduled shifts and public holidays.',
    'fr': 'Consultez les quarts planifiés et les jours fériés à venir.',
    'es': 'Consulta tus turnos programados y los días festivos.',
  },
  'Open calendar': {
    'en': 'Open calendar',
    'fr': 'Ouvrir le calendrier',
    'es': 'Abrir calendario',
  },
  'No upcoming shifts': {
    'en': 'No upcoming shifts',
    'fr': 'Aucun quart à venir',
    'es': 'No hay próximos turnos',
  },
  'Scheduled shifts and holidays will appear here.': {
    'en': 'Scheduled shifts and holidays will appear here.',
    'fr': 'Les quarts planifiés et les jours fériés apparaîtront ici.',
    'es': 'Los turnos y feriados aparecerán aquí cuando estén programados.',
  },
  'Your locations': {
    'en': 'Your locations',
    'fr': 'Vos établissements',
    'es': 'Tus ubicaciones',
  },
  'Work locations assigned to your profile.': {
    'en': 'Work locations assigned to your profile.',
    'fr': 'Établissements attribués à votre profil.',
    'es': 'Sucursales asociadas a tu perfil.',
  },
  'My calendar': {
    'en': 'My calendar',
    'fr': 'Mon calendrier',
    'es': 'Mi calendario',
  },
  'Weekly schedules, special shifts, holidays and time off.': {
    'en': 'Weekly schedules, special shifts, holidays and time off.',
    'fr': 'Horaires hebdomadaires, quarts spéciaux, jours fériés et congés.',
    'es': 'Horarios semanales, turnos especiales, feriados y ausencias.',
  },
  'Previous month': {
    'en': 'Previous month',
    'fr': 'Mois précédent',
    'es': 'Mes anterior',
  },
  'Next month': {
    'en': 'Next month',
    'fr': 'Mois suivant',
    'es': 'Mes siguiente',
  },
  'Scheduled events for this date.': {
    'en': 'Scheduled events for this date.',
    'fr': 'Événements prévus à cette date.',
    'es': 'Eventos programados para esta fecha.',
  },
  'No events': {
    'en': 'No events',
    'fr': 'Aucun événement',
    'es': 'Sin eventos',
  },
  'There are no shifts, holidays or time off on this date.': {
    'en': 'There are no shifts, holidays or time off on this date.',
    'fr': 'Aucun quart, jour férié ou congé à cette date.',
    'es': 'No hay turnos, feriados ni ausencias en esta fecha.',
  },
  'Review your clock-ins, clock-outs and recorded hours.': {
    'en': 'Review your clock-ins, clock-outs and recorded hours.',
    'fr':
        'Consultez vos heures d’arrivée, de départ et les heures enregistrées.',
    'es': 'Consulta tus entradas, salidas y horas registradas.',
  },
  'No shifts recorded': {
    'en': 'No shifts recorded',
    'fr': 'Aucun quart enregistré',
    'es': 'No hay turnos registrados',
  },
  'Your shifts will appear here after you clock in.': {
    'en': 'Your shifts will appear here after you clock in.',
    'fr': 'Vos quarts apparaîtront ici après votre pointage.',
    'es': 'Tus turnos aparecerán aquí después de fichar.',
  },
  'Completed': {'en': 'Completed', 'fr': 'Terminé', 'es': 'Completado'},
  'Still clocked in': {
    'en': 'Still clocked in',
    'fr': 'Toujours pointé',
    'es': 'Turno abierto',
  },
  'Request time off and follow its status.': {
    'en': 'Request time off and follow its status.',
    'fr': 'Demandez un congé et suivez son statut.',
    'es': 'Solicita vacaciones o una ausencia y consulta su estado.',
  },
  'New request': {
    'en': 'New request',
    'fr': 'Nouvelle demande',
    'es': 'Nueva solicitud',
  },
  'For your privacy, do not include medical details in notes.': {
    'en': 'For your privacy, do not include medical details in notes.',
    'fr':
        'Pour protéger votre vie privée, n’incluez pas de renseignements médicaux dans les notes.',
    'es':
        'Para proteger tu privacidad, no incluyas información médica en las notas.',
  },
  'No requests yet': {
    'en': 'No requests yet',
    'fr': 'Aucune demande pour le moment',
    'es': 'No tienes solicitudes',
  },
  'Your requests will appear here.': {
    'en': 'Your requests will appear here.',
    'fr': 'Vos demandes apparaîtront ici.',
    'es': 'Tus solicitudes aparecerán aquí.',
  },
  'Actions': {'en': 'Actions', 'fr': 'Actions', 'es': 'Acciones'},
  'Reviewer note': {
    'en': 'Reviewer note',
    'fr': 'Note du responsable',
    'es': 'Nota del revisor',
  },
  'Vacation': {'en': 'Vacation', 'fr': 'Vacances', 'es': 'Vacaciones'},
  'Sick leave': {
    'en': 'Sick leave',
    'fr': 'Congé de maladie',
    'es': 'Enfermedad',
  },
  'Other time off': {
    'en': 'Other time off',
    'fr': 'Autre congé',
    'es': 'Otra ausencia',
  },
  'Approved': {'en': 'Approved', 'fr': 'Approuvée', 'es': 'Aprobada'},
  'Declined': {'en': 'Declined', 'fr': 'Refusée', 'es': 'Rechazada'},
  'Withdrawn': {'en': 'Withdrawn', 'fr': 'Retirée', 'es': 'Retirada'},
  'Pending': {'en': 'Pending', 'fr': 'En attente', 'es': 'Pendiente'},
  'Select date': {
    'en': 'Select date',
    'fr': 'Choisir une date',
    'es': 'Seleccionar fecha',
  },
  'Choose time': {
    'en': 'Choose time',
    'fr': 'Choisir une heure',
    'es': 'Elegir hora',
  },
  'Select the dates.': {
    'en': 'Select the dates.',
    'fr': 'Sélectionnez les dates.',
    'es': 'Selecciona las fechas.',
  },
  'End date must be after start date.': {
    'en': 'End date must be after start date.',
    'fr': 'La date de fin doit être postérieure à la date de début.',
    'es': 'La fecha final debe ser posterior.',
  },
  'A partial-day request must be for one day.': {
    'en': 'A partial-day request must be for one day.',
    'fr': 'Une demande partielle doit porter sur une seule journée.',
    'es': 'Una solicitud parcial debe ser de un solo día.',
  },
  'Select start and end times.': {
    'en': 'Select start and end times.',
    'fr': 'Sélectionnez les heures de début et de fin.',
    'es': 'Selecciona las horas de inicio y fin.',
  },
  'End time must be later.': {
    'en': 'End time must be later.',
    'fr': 'L’heure de fin doit être postérieure.',
    'es': 'La hora de fin debe ser posterior.',
  },
  'Submit request': {
    'en': 'Submit request',
    'fr': 'Soumettre la demande',
    'es': 'Enviar solicitud',
  },
  'Temporary password': {
    'en': 'Temporary password',
    'fr': 'Mot de passe temporaire',
    'es': 'Contraseña temporal',
  },
  'New password (12+ characters)': {
    'en': 'New password (12+ characters)',
    'fr': 'Nouveau mot de passe (12 caractères ou plus)',
    'es': 'Nueva contraseña (12+ caracteres)',
  },
  'Añadir sucursal': {
    'en': 'Add location',
    'fr': 'Ajouter un établissement',
    'es': 'Añadir sucursal',
  },
  'Todos': {'en': 'All', 'fr': 'Tous', 'es': 'Todos'},
  'Acciones del turno': {
    'en': 'Shift actions',
    'fr': 'Actions du quart',
    'es': 'Acciones del turno',
  },
  'La dirección del API no está configurada. Define API_BASE_URL para iniciar el panel.': {
    'en':
        'The API address is not configured. Set API_BASE_URL to open the dashboard.',
    'fr':
        'L’adresse de l’API n’est pas configurée. Définissez API_BASE_URL pour ouvrir le tableau de bord.',
    'es':
        'La dirección del API no está configurada. Define API_BASE_URL para iniciar el panel.',
  },
  'Correo del empleado': {
    'en': 'Employee email',
    'fr': 'Courriel de l’employé',
    'es': 'Correo del empleado',
  },
  'Se generará una contraseña temporal de un solo uso. El empleado tendrá que cambiarla al entrar.': {
    'en':
        'A one-time temporary password will be generated. The employee must change it at first sign-in.',
    'fr':
        'Un mot de passe temporaire à usage unique sera généré. L’employé devra le modifier à sa première connexion.',
    'es':
        'Se generará una contraseña temporal de un solo uso. El empleado tendrá que cambiarla al entrar.',
  },
  'Crear acceso': {
    'en': 'Create access',
    'fr': 'Créer l’accès',
    'es': 'Crear acceso',
  },
  'Nota para el empleado (opcional)': {
    'en': 'Note to employee (optional)',
    'fr': 'Note à l’employé (facultatif)',
    'es': 'Nota para el empleado (opcional)',
  },
  'Fecha contratación (YYYY-MM-DD)': {
    'en': 'Hire date (YYYY-MM-DD)',
    'fr': 'Date d’embauche (AAAA-MM-JJ)',
    'es': 'Fecha contratación (YYYY-MM-DD)',
  },
  'Vigente desde (YYYY-MM-DD)': {
    'en': 'Effective from (YYYY-MM-DD)',
    'fr': 'En vigueur à partir du (AAAA-MM-JJ)',
    'es': 'Vigente desde (YYYY-MM-DD)',
  },
  'Fecha de entrada': {
    'en': 'Clock-in date',
    'fr': 'Date d’arrivée',
    'es': 'Fecha de entrada',
  },
  'Fecha de salida (opcional)': {
    'en': 'Clock-out date (optional)',
    'fr': 'Date de départ (facultative)',
    'es': 'Fecha de salida (opcional)',
  },
  'Hora (HH:mm)': {
    'en': 'Time (HH:mm)',
    'fr': 'Heure (HH:mm)',
    'es': 'Hora (HH:mm)',
  },
  'Zona horaria de la sucursal': {
    'en': 'Location time zone',
    'fr': 'Fuseau horaire de l’établissement',
    'es': 'Zona horaria de la sucursal',
  },
  'Revisa las fechas y horas del turno.': {
    'en': 'Check the shift dates and times.',
    'fr': 'Vérifiez les dates et heures du quart.',
    'es': 'Revisa las fechas y horas del turno.',
  },
  'El descanso no pagado se resta de las horas. Los turnos especiales se programan desde el menú del empleado.': {
    'en':
        'Unpaid breaks are deducted from hours. Schedule special shifts from the employee actions menu.',
    'fr':
        'Les pauses non rémunérées sont déduites des heures. Planifiez les quarts spéciaux dans le menu des actions de l’employé.',
    'es':
        'El descanso no pagado se resta de las horas. Los turnos especiales se programan desde el menú del empleado.',
  },
  'Importar': {'en': 'Import', 'fr': 'Importer', 'es': 'Importar'},
  'Fecha (YYYY-MM-DD)': {
    'en': 'Date (YYYY-MM-DD)',
    'fr': 'Date (AAAA-MM-JJ)',
    'es': 'Fecha (YYYY-MM-DD)',
  },
  'Descanso': {'en': 'Break', 'fr': 'Pause', 'es': 'Descanso'},
  'Nota opcional': {
    'en': 'Optional note',
    'fr': 'Note facultative',
    'es': 'Nota opcional',
  },
  'Crear empleado': {
    'en': 'Create employee',
    'fr': 'Créer un employé',
    'es': 'Crear empleado',
  },
  'America/Toronto': {
    'en': 'America/Toronto',
    'fr': 'America/Toronto',
    'es': 'America/Toronto',
  },
  'Jurisdicción de empleo': {
    'en': 'Employment jurisdiction',
    'fr': 'Juridiction du travail',
    'es': 'Jurisdicción de empleo',
  },
  'Feriado de Pascua aplicable': {
    'en': 'Applicable Easter holiday',
    'fr': 'Jour férié de Pâques applicable',
    'es': 'Feriado de Pascua aplicable',
  },
  'Entrada (ISO 8601 con offset)': {
    'en': 'Clock-in (ISO 8601 with offset)',
    'fr': 'Heure d’arrivée (ISO 8601 avec décalage)',
    'es': 'Entrada (ISO 8601 con offset)',
  },
  'Salida; vacío para dejar turno abierto': {
    'en': 'Clock-out; leave blank to keep shift open',
    'fr': 'Heure de départ; laisser vide pour garder le quart ouvert',
    'es': 'Salida; vacío para dejar turno abierto',
  },
  'Motivo obligatorio': {
    'en': 'Reason required',
    'fr': 'Motif obligatoire',
    'es': 'Motivo obligatorio',
  },
  'Guardar corrección': {
    'en': 'Save correction',
    'fr': 'Enregistrer la correction',
    'es': 'Guardar corrección',
  },
  'Retirar': {'en': 'Withdraw', 'fr': 'Retirer', 'es': 'Retirar'},
  'Consulta tus turnos, revisa tus horas y envía solicitudes de ausencia de forma segura.': {
    'en':
        'Review your shifts and hours, and securely submit time-off requests.',
    'fr':
        'Consultez vos quarts et vos heures, et soumettez vos demandes de congé en toute sécurité.',
    'es':
        'Consulta tus turnos, revisa tus horas y envía solicitudes de ausencia de forma segura.',
  },
  '¿No puedes entrar? Contacta a tu administrador para restablecer el acceso.': {
    'en':
        'Having trouble signing in? Contact your administrator to restore access.',
    'fr':
        'Vous n’arrivez pas à vous connecter? Contactez votre administrateur pour rétablir l’accès.',
    'es':
        '¿No puedes entrar? Contacta a tu administrador para restablecer el acceso.',
  },
  'Resumen': {'en': 'Overview', 'fr': 'Aperçu', 'es': 'Resumen'},
  'Calendario': {'en': 'Calendar', 'fr': 'Calendrier', 'es': 'Calendario'},
  'Mis turnos': {'en': 'My shifts', 'fr': 'Mes quarts', 'es': 'Mis turnos'},
  'Confirma la elegibilidad y los acuerdos requeridos por la jurisdicción.': {
    'en': 'Confirm eligibility and agreements required by the jurisdiction.',
    'fr':
        'Confirmez l’admissibilité et les ententes exigées par la juridiction.',
    'es':
        'Confirma la elegibilidad y los acuerdos requeridos por la jurisdicción.',
  },
  'Faltan períodos de nómina históricos para cubrir toda la ventana legal.': {
    'en':
        'Historical payroll periods are missing for the full statutory lookback.',
    'fr':
        'Il manque des périodes de paie pour couvrir toute la période de référence légale.',
    'es':
        'Faltan períodos de nómina históricos para cubrir toda la ventana legal.',
  },
  'No hay datos suficientes para calcular el pago legal del feriado.': {
    'en': 'There is not enough data to calculate statutory holiday pay.',
    'fr':
        'Les données sont insuffisantes pour calculer l’indemnité légale de jour férié.',
    'es': 'No hay datos suficientes para calcular el pago legal del feriado.',
  },
  'Selecciona y documenta el pago en efectivo o el día sustituto permitido.': {
    'en': 'Select and document the permitted cash or substitute-day option.',
    'fr':
        'Choisissez et consignez l’option permise : prime en argent ou congé compensatoire.',
    'es':
        'Selecciona y documenta el pago en efectivo o el día sustituto permitido.',
  },
  'La opción de pago por trabajar el feriado no se ha seleccionado.': {
    'en': 'The holiday-work payment option has not been selected.',
    'fr':
        'L’option de rémunération pour le travail un jour férié n’a pas été choisie.',
    'es': 'La opción de pago por trabajar el feriado no se ha seleccionado.',
  },
  'Confirma el acuerdo requerido para el día sustituto pagado.': {
    'en': 'Confirm the agreement required for the paid substitute day.',
    'fr': 'Confirmez l’entente requise pour le congé compensatoire payé.',
    'es': 'Confirma el acuerdo requerido para el día sustituto pagado.',
  },
  'Verifica si el salario anual ya incluye el pago del feriado.': {
    'en': 'Verify whether annual salary already includes holiday pay.',
    'fr':
        'Vérifiez si le salaire annuel comprend déjà l’indemnité de jour férié.',
    'es': 'Verifica si el salario anual ya incluye el pago del feriado.',
  },
  'El tiempo entre entrada y salida no descuenta descansos no pagados.': {
    'en': 'Clock-in to clock-out elapsed time does not deduct unpaid breaks.',
    'fr':
        'Le temps entre l’arrivée et le départ ne déduit pas les pauses non rémunérées.',
    'es': 'El tiempo entre entrada y salida no descuenta descansos no pagados.',
  },
  'Turno': {'en': 'Shift', 'fr': 'Quart', 'es': 'Turno'},
  'Feriado': {'en': 'Holiday', 'fr': 'Jour férié', 'es': 'Feriado'},
  'Ausencia': {'en': 'Time off', 'fr': 'Congé', 'es': 'Ausencia'},
  'verificar feriado': {
    'en': 'verify holiday',
    'fr': 'jour férié à vérifier',
    'es': 'verificar feriado',
  },
  'Adicional bruto estimado': {
    'en': 'Estimated gross add-on',
    'fr': 'Supplément brut estimé',
    'es': 'Adicional bruto estimado',
  },
  'Registrado': {'en': 'Recorded', 'fr': 'Enregistré', 'es': 'Registrado'},
  'Turno especial': {
    'en': 'Special shift',
    'fr': 'Quart spécial',
    'es': 'Turno especial',
  },
  'Programado': {'en': 'Scheduled', 'fr': 'Planifié', 'es': 'Programado'},
  'En curso': {'en': 'In progress', 'fr': 'En cours', 'es': 'En curso'},
  'Este turno coincide con una ausencia aprobada. Contacta a tu manager para confirmar.': {
    'en':
        'This shift overlaps approved time off. Contact your manager to confirm.',
    'fr':
        'Ce quart chevauche un congé approuvé. Contactez votre gestionnaire pour confirmer.',
    'es':
        'Este turno coincide con una ausencia aprobada. Contacta a tu manager para confirmar.',
  },
  'Día sustituto estimado pendiente.': {
    'en': 'Estimated substitute paid day is outstanding.',
    'fr': 'Un congé compensatoire payé estimé reste à planifier.',
    'es': 'Día sustituto estimado pendiente.',
  },
  'Estimación preliminar · requiere revisión:': {
    'en': 'Preliminary estimate · review required:',
    'fr': 'Estimation préliminaire · vérification requise :',
    'es': 'Estimación preliminar · requiere revisión:',
  },
  'Para proteger tu privacidad, no incluyas información médica en las notas.': {
    'en': 'For your privacy, do not include medical details in notes.',
    'fr':
        'Pour protéger votre vie privée, n’incluez pas de renseignements médicaux dans les notes.',
    'es':
        'Para proteger tu privacidad, no incluyas información médica en las notas.',
  },
  'Aquí tienes un resumen claro de tu actividad y tus solicitudes.': {
    'en': 'Here is a clear overview of your activity and requests.',
    'fr': 'Voici un aperçu clair de votre activité et de vos demandes.',
    'es': 'Aquí tienes un resumen claro de tu actividad y tus solicitudes.',
  },
  'Solicitar ausencia': {
    'en': 'Request time off',
    'fr': 'Demander un congé',
    'es': 'Solicitar ausencia',
  },
  'Ingresa la contraseña temporal.': {
    'en': 'Enter your temporary password.',
    'fr': 'Saisissez votre mot de passe temporaire.',
    'es': 'Ingresa la contraseña temporal.',
  },
  'Usa al menos 12 caracteres.': {
    'en': 'Use at least 12 characters.',
    'fr': 'Utilisez au moins 12 caractères.',
    'es': 'Usa al menos 12 caracteres.',
  },
  'Las contraseñas no coinciden.': {
    'en': 'Passwords do not match.',
    'fr': 'Les mots de passe ne correspondent pas.',
    'es': 'Las contraseñas no coinciden.',
  },
  'Confirmar nueva contraseña': {
    'en': 'Confirm new password',
    'fr': 'Confirmer le nouveau mot de passe',
    'es': 'Confirmar nueva contraseña',
  },
  'Tipo de ausencia': {
    'en': 'Time-off type',
    'fr': 'Type de congé',
    'es': 'Tipo de ausencia',
  },
  'Sucursal para revisión': {
    'en': 'Location for review',
    'fr': 'Établissement responsable de l’approbation',
    'es': 'Sucursal para revisión',
  },
  'Solo parte del día': {
    'en': 'Part of a day',
    'fr': 'Une partie de la journée',
    'es': 'Solo parte del día',
  },
  'Para una sola fecha': {
    'en': 'For one date',
    'fr': 'Pour une seule date',
    'es': 'Para una sola fecha',
  },
  'No incluyas información médica.': {
    'en': 'Do not include medical details.',
    'fr': 'N’incluez pas de renseignements médicaux.',
    'es': 'No incluyas información médica.',
  },
  'Pega datos de períodos de nómina. Formato CSV: inicio,fin,salario_regular_sin_horas_extra,pago_vacaciones,días_pagados. Ejemplo: 2026-10-05,2026-10-18,1600,64,10. No incluyas comisiones ni horas extra en salario regular.': {
    'en':
        'Paste payroll periods as CSV: start,end,regular_wages_excluding_overtime,vacation_pay,paid_days. Example: 2026-10-05,2026-10-18,1600,64,10. Exclude commissions and overtime from regular wages.',
    'fr':
        'Collez les périodes de paie au format CSV : début,fin,salaire régulier sans heures supplémentaires,indemnité de vacances,jours payés. Exemple : 2026-10-05,2026-10-18,1600,64,10. Excluez les commissions et les heures supplémentaires du salaire régulier.',
    'es':
        'Pega datos de períodos de nómina. Formato CSV: inicio,fin,salario_regular_sin_horas_extra,pago_vacaciones,días_pagados. Ejemplo: 2026-10-05,2026-10-18,1600,64,10. No incluyas comisiones ni horas extra en salario regular.',
  },
  'Shift': {'en': 'Shift', 'fr': 'Quart', 'es': 'Turno'},
  'That code could not be verified. Check it and try again.': {
    'en': 'That code could not be verified. Check it and try again.',
    'fr': 'Ce code n’a pas pu être vérifié. Vérifiez-le et réessayez.',
    'es': 'No se pudo verificar ese código. Revísalo e inténtalo de nuevo.',
  },
  'You must be at an assigned work location to record attendance.': {
    'en': 'You must be at an assigned work location to record attendance.',
    'fr':
        'Vous devez être à un établissement qui vous est attribué pour pointer.',
    'es': 'Debes estar en una sucursal asignada para registrar asistencia.',
  },
  'You must clock out at the same work location where your shift started.': {
    'en':
        'You must clock out at the same work location where your shift started.',
    'fr':
        'Vous devez pointer votre départ au même établissement que celui du début du quart.',
    'es':
        'Debes registrar la salida en la misma sucursal donde comenzó el turno.',
  },
  'Your location is not accurate enough. Move near a window and try again.': {
    'en':
        'Your location is not accurate enough. Move near a window and try again.',
    'fr':
        'Votre position n’est pas assez précise. Approchez-vous d’une fenêtre et réessayez.',
    'es':
        'Tu ubicación no es suficientemente precisa. Acércate a una ventana e inténtalo de nuevo.',
  },
  'You must be at the work location to record attendance.': {
    'en': 'You must be at the work location to record attendance.',
    'fr': 'Vous devez être à votre lieu de travail pour pointer.',
    'es': 'Debes estar en la ubicación de trabajo para registrar asistencia.',
  },
  'Turn on location services on this device to clock in or out.': {
    'en': 'Turn on location services on this device to clock in or out.',
    'fr':
        'Activez les services de localisation pour pointer votre arrivée ou votre départ.',
    'es':
        'Activa los servicios de ubicación en este dispositivo para registrar entrada o salida.',
  },
  'Location permission is required to clock in or out.': {
    'en': 'Location permission is required to clock in or out.',
    'fr': 'L’autorisation de localisation est requise pour pointer.',
    'es': 'Se necesita permiso de ubicación para registrar entrada o salida.',
  },
  'Location permission is blocked. Enable it in this device’s settings.': {
    'en':
        'Location permission is blocked. Enable it in this device’s settings.',
    'fr':
        'L’autorisation de localisation est bloquée. Activez-la dans les réglages de cet appareil.',
    'es':
        'El permiso de ubicación está bloqueado. Actívalo en la configuración del dispositivo.',
  },
  'Could not determine your location. Check the device signal and try again.': {
    'en':
        'Could not determine your location. Check the device signal and try again.',
    'fr':
        'Impossible de déterminer votre position. Vérifiez le signal de l’appareil et réessayez.',
    'es':
        'No se pudo determinar tu ubicación. Revisa la señal del dispositivo e inténtalo de nuevo.',
  },
  'No tax deductions estimated': {
    'en': 'No tax deductions estimated',
    'fr': 'Aucune déduction fiscale estimée',
    'es': 'Sin estimación de deducciones',
  },
  'Nota (opcional)': {
    'en': 'Note (optional)',
    'fr': 'Note (facultative)',
    'es': 'Nota (opcional)',
  },
  'Shift recorded': {
    'en': 'Shift recorded',
    'fr': 'Quart enregistré',
    'es': 'Turno registrado',
  },
  'Regular hours': {
    'en': 'Regular hours',
    'fr': 'Heures régulières',
    'es': 'Horas regulares',
  },
  'Geofence: radius': {
    'en': 'Geofence: radius',
    'fr': 'Géorepérage : rayon',
    'es': 'Geocerca: radio',
  },
  'Portal': {'en': 'Portal', 'fr': 'Portail', 'es': 'Portal'},
  'Enter your 6-digit employee code.': {
    'en': 'Enter your 6-digit employee code.',
    'fr': 'Saisissez votre code d’employé à 6 chiffres.',
    'es': 'Ingresa tu código de empleado de 6 dígitos.',
  },
  'Your employee profile is not assigned to an active work location.': {
    'en': 'Your employee profile is not assigned to an active work location.',
    'fr': 'Votre profil d’employé n’est attribué à aucun établissement actif.',
    'es': 'Tu perfil no tiene asignada una ubicación de trabajo activa.',
  },
  'Attendance can only be recorded on the company network.': {
    'en': 'Attendance can only be recorded on the company network.',
    'fr': 'Le pointage est permis uniquement sur le réseau de l’entreprise.',
    'es': 'La asistencia solo se puede registrar en la red de la empresa.',
  },
  'Too many attempts from this device. Please wait a few minutes and try again.': {
    'en':
        'Too many attempts from this device. Please wait a few minutes and try again.',
    'fr':
        'Trop de tentatives depuis cet appareil. Attendez quelques minutes puis réessayez.',
    'es':
        'Demasiados intentos desde este dispositivo. Espera unos minutos e inténtalo de nuevo.',
  },
  'The employee was not found.': {
    'en': 'The employee was not found.',
    'fr': 'Employé introuvable.',
    'es': 'No se encontró al empleado.',
  },
  'Clock-in recorded for': {
    'en': 'Clock-in recorded for',
    'fr': 'Arrivée enregistrée pour',
    'es': 'Entrada registrada para',
  },
  'Clock-out recorded for ': {
    'en': 'Clock-out recorded for ',
    'fr': 'Départ enregistré pour ',
    'es': 'Salida registrada para ',
  },
  'Confirm jurisdiction-specific eligibility and required agreements.': {
    'en': 'Confirm jurisdiction-specific eligibility and required agreements.',
    'fr':
        'Confirmez l’admissibilité et les ententes exigées par la juridiction.',
    'es':
        'Confirma la elegibilidad y los acuerdos requeridos por la jurisdicción.',
  },
  'Historical payroll is incomplete for the statutory lookback period.': {
    'en': 'Historical payroll is incomplete for the statutory lookback period.',
    'fr':
        'L’historique de paie est incomplet pour la période de référence légale.',
    'es':
        'Faltan períodos de nómina históricos para cubrir toda la ventana legal.',
  },
  'Select and document the legally permitted cash or substitute-day option.': {
    'en':
        'Select and document the legally permitted cash or substitute-day option.',
    'fr':
        'Choisissez et consignez l’option permise : prime en argent ou congé compensatoire.',
    'es':
        'Selecciona y documenta el pago en efectivo o el día sustituto permitido.',
  },
  'Confirm the agreement required for the substitute paid day.': {
    'en': 'Confirm the agreement required for the substitute paid day.',
    'fr': 'Confirmez l’entente requise pour le congé compensatoire payé.',
    'es': 'Confirma el acuerdo requerido para el día sustituto pagado.',
  },
  'Clock-in/out elapsed time does not subtract unpaid breaks.': {
    'en': 'Clock-in/out elapsed time does not subtract unpaid breaks.',
    'fr':
        'Le temps entre l’arrivée et le départ ne déduit pas les pauses non rémunérées.',
    'es': 'El tiempo entre entrada y salida no descuenta descansos no pagados.',
  },
  'Holiday shift': {
    'en': 'Holiday shift',
    'fr': 'Quart un jour férié',
    'es': 'Turno en feriado',
  },
};

String translateUiText(String text, Locale locale) {
  final language = const ['en', 'fr', 'es'].contains(locale.languageCode)
      ? locale.languageCode
      : 'en';
  final entry = _translations[text] ?? _translations[text.trimRight()];
  if (entry != null) {
    final trailing = text.substring(text.trimRight().length);
    return '${entry[language] ?? text.trimRight()}$trailing';
  }
  for (final candidate in _translations.values) {
    if (candidate['en'] == text ||
        candidate['fr'] == text ||
        candidate['es'] == text) {
      return candidate[language] ?? text;
    }
  }
  return _translateTemplate(text, language);
}

String _translateTemplate(String text, String language) {
  final geofence = RegExp(
    r'^Geocerca: radio de (.+) m · precisión máxima de (.+) m$',
  ).firstMatch(text);
  if (geofence != null) {
    return switch (language) {
      'fr' =>
        'Géorepérage : rayon de ${geofence.group(1)} m · précision maximale de ${geofence.group(2)} m',
      'en' =>
        'Geofence: ${geofence.group(1)} m radius · maximum accuracy ${geofence.group(2)} m',
      _ => text,
    };
  }
  final weeklyHours = RegExp(
    r'^Horas en el horario: (.+) h/semana\.(.*)$',
  ).firstMatch(text);
  if (weeklyHours != null) {
    return switch (language) {
      'fr' =>
        'Heures prévues : ${weeklyHours.group(1)} h/semaine.${weeklyHours.group(2)!.isEmpty ? '' : ' La rémunération est brute; aucune déduction ni aucun salaire net ne sont estimés.'}',
      'en' =>
        'Scheduled hours: ${weeklyHours.group(1)} hrs/week.${weeklyHours.group(2)!.isEmpty ? '' : ' Pay is gross; taxes and take-home pay are not estimated.'}',
      _ => text,
    };
  }
  final payHistoryImport = RegExp(
    r'^(\d+) períodos de nómina registrados\.$',
  ).firstMatch(text);
  if (payHistoryImport != null) {
    return switch (language) {
      'fr' => '${payHistoryImport.group(1)} périodes de paie enregistrées.',
      'en' => '${payHistoryImport.group(1)} payroll periods recorded.',
      _ => text,
    };
  }
  final firstName = RegExp(r'^Hello, (.+)$').firstMatch(text);
  if (firstName != null) {
    return switch (language) {
      'fr' => 'Bonjour, ${firstName.group(1)}',
      'es' => 'Hola, ${firstName.group(1)}',
      _ => text,
    };
  }
  if (text.startsWith('Hola, ')) {
    final name = text.substring('Hola, '.length);
    return switch (language) {
      'fr' => 'Bonjour, $name',
      'en' => 'Hello, $name',
      _ => text,
    };
  }
  if (text.startsWith('Hello, ')) {
    final name = text.substring('Hello, '.length);
    return switch (language) {
      'fr' => 'Bonjour, $name',
      'es' => 'Hola, $name',
      _ => text,
    };
  }
  if (text.startsWith('Empleado · ')) {
    return text.replaceFirst('Empleado · ', switch (language) {
      'fr' => 'Employé · ',
      'en' => 'Employee · ',
      _ => 'Empleado · ',
    });
  }
  final pinReset = RegExp(
    r'^El código actual de (.+) dejará de funcionar\. ¿Quieres generar uno nuevo\?$',
  ).firstMatch(text);
  if (pinReset != null) {
    return switch (language) {
      'fr' =>
        'Le code actuel de ${pinReset.group(1)} cessera de fonctionner. Voulez-vous en générer un nouveau?',
      'en' =>
        'The current code for ${pinReset.group(1)} will stop working. Do you want to generate a new one?',
      _ => text,
    };
  }
  final portalReset = RegExp(
    r'^La contraseña actual de (.+) dejará de funcionar y sus sesiones abiertas se cerrarán\.$',
  ).firstMatch(text);
  if (portalReset != null) {
    return switch (language) {
      'fr' =>
        'Le mot de passe actuel de ${portalReset.group(1)} cessera de fonctionner et ses sessions actives seront fermées.',
      'en' =>
        'The current password for ${portalReset.group(1)} will stop working and their active sessions will be signed out.',
      _ => text,
    };
  }
  final adjustmentAuthor = RegExp(r'^Por (.+) · (.+)$').firstMatch(text);
  if (adjustmentAuthor != null) {
    return switch (language) {
      'fr' => 'Par ${adjustmentAuthor.group(1)} · ${adjustmentAuthor.group(2)}',
      'en' => 'By ${adjustmentAuthor.group(1)} · ${adjustmentAuthor.group(2)}',
      _ => text,
    };
  }
  final shiftEditor = RegExp(r'^Turnos especiales · (.+)$').firstMatch(text);
  if (shiftEditor != null) {
    return switch (language) {
      'fr' => 'Quarts spéciaux · ${shiftEditor.group(1)}',
      'en' => 'Special shifts · ${shiftEditor.group(1)}',
      _ => text,
    };
  }
  final roleSuffix = RegExp(
    r'^(.+) · (Administrador|Manager)$',
  ).firstMatch(text);
  if (roleSuffix != null) {
    final role = roleSuffix.group(2) == 'Administrador'
        ? switch (language) {
            'fr' => 'Administrateur',
            'en' => 'Administrator',
            _ => 'Administrador',
          }
        : switch (language) {
            'fr' => 'Gestionnaire',
            'en' => 'Manager',
            _ => 'Manager',
          };
    return '${roleSuffix.group(1)} · $role';
  }
  final radius = RegExp(
    r'^Radio (.+) m · precisión máx\. (.+) m · (.+)$',
  ).firstMatch(text);
  if (radius != null) {
    return switch (language) {
      'fr' =>
        'Rayon ${radius.group(1)} m · précision max. ${radius.group(2)} m · ${radius.group(3)}',
      'en' =>
        'Radius ${radius.group(1)} m · max accuracy ${radius.group(2)} m · ${radius.group(3)}',
      _ => text,
    };
  }
  final recorded = RegExp(
    r'^(Clock-in recorded|Clock-out recorded) for (.+?)(?: at (.+))?\.$',
  ).firstMatch(text);
  if (recorded != null) {
    final action = recorded.group(1) == 'Clock-in recorded'
        ? switch (language) {
            'fr' => 'Arrivée enregistrée',
            'es' => 'Entrada registrada',
            _ => 'Clock-in recorded',
          }
        : switch (language) {
            'fr' => 'Départ enregistré',
            'es' => 'Salida registrada',
            _ => 'Clock-out recorded',
          };
    final location = recorded.group(3);
    return switch (language) {
      'fr' =>
        '$action pour ${recorded.group(2)}${location == null ? '' : ' à $location'}.',
      'es' =>
        '$action para ${recorded.group(2)}${location == null ? '' : ' en $location'}.',
      _ =>
        '$action for ${recorded.group(2)}${location == null ? '' : ' at $location'}.',
    };
  }
  if (text.startsWith('Radio ')) return text;
  return text;
}

class LocalizedText extends Text {
  const LocalizedText(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    final translated = translateUiText(
      data ?? '',
      Localizations.localeOf(context),
    );
    if (translated == data) return super.build(context);
    return Text(
      translated,
      key: key,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}
