import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/auth_repository.dart';
import '../data/diagnostico_repository.dart';
import '../data/diagnosticos_local.dart';
import '../models/banana_diagnosis.dart';
import '../models/banana_leaf_validation.dart';
import '../models/terreno.dart';
import '../services/banana_diagnosis_service.dart';
import '../services/banana_leaf_validator.dart';
import '../services/image_quality_analyzer.dart';
import '../services/lost_image_recovery.dart';
import '../state/diagnosticos_offline.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_format.dart';
import '../theme/agrovida_motion.dart';
import '../theme/agrovida_theme.dart';
import '../widgets/agrovida_badge.dart';
import '../widgets/app_section_header.dart';
import '../widgets/expandable_photo.dart';

part 'diagnostico/diagnostico_header.dart';
part 'diagnostico/diagnostico_guardados.dart';
part 'diagnostico/diagnostico_capture.dart';
part 'diagnostico/diagnostico_quality.dart';
part 'diagnostico/diagnostico_result.dart';
part 'diagnostico/diagnostico_save.dart';
part 'diagnostico/diagnostico_supporting.dart';

class DiagnosticoPage extends StatefulWidget {
  const DiagnosticoPage({
    super.key,
    this.imagePicker,
    this.qualityAnalyzer = const ImageQualityAnalyzer(),
    this.lostImageRecovery = const LostImageRecovery(),
    this.diagnosisAnalyzer,
    this.leafValidator,
    this.authenticatedUser,
    this.terrenoStore,
    this.apiRepository,
    this.onOpenAccount,
  });

  final ImagePicker? imagePicker;
  final ImageQualityAnalyzer qualityAnalyzer;
  final LostImageRecovery lostImageRecovery;
  final BananaDiagnosisAnalyzer? diagnosisAnalyzer;
  final BananaLeafValidator? leafValidator;
  final AuthenticatedUser? authenticatedUser;
  final TerrenoStore? terrenoStore;
  final DiagnosticoApiRepository? apiRepository;
  final VoidCallback? onOpenAccount;

  @override
  State<DiagnosticoPage> createState() => _DiagnosticoPageState();
}

class _DiagnosticoPageState extends State<DiagnosticoPage> {
  late final ImagePicker _imagePicker;
  late final BananaDiagnosisAnalyzer _diagnosisAnalyzer;
  late final BananaLeafValidator _leafValidator;
  late final bool _ownsDiagnosisAnalyzer;
  late final bool _ownsLeafValidator;
  XFile? _selectedImage;
  ImageQualityResult? _qualityResult;
  BananaDiagnosisResult? _diagnosisResult;
  BananaLeafValidationResult? _leafValidationResult;
  bool _isAnalyzing = false;
  bool _isUploading = false;
  bool _uploadSucceeded = false;
  bool _wasRecovered = false;
  bool _usedFallbackAnalysis = false;
  String? _errorMessage;
  String? _uploadMessage;
  String? _registroLocalId;
  String? _selectedParcelaPublicId;
  String _imageOrigin = 'GALERIA';
  DateTime? _capturedAt;

  DiagnosticosOffline? get _guardados => switch (widget.apiRepository) {
    final DiagnosticosOffline repositorio => repositorio,
    _ => null,
  };

  void _actualizarGuardados() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _imagePicker = widget.imagePicker ?? ImagePicker();
    _ownsDiagnosisAnalyzer = widget.diagnosisAnalyzer == null;
    _diagnosisAnalyzer =
        widget.diagnosisAnalyzer ?? TfliteBananaDiagnosisService();
    _ownsLeafValidator = widget.leafValidator == null;
    _leafValidator = widget.leafValidator ?? TfliteBananaLeafValidator();
    widget.terrenoStore?.addListener(_onTerrenosChanged);
    _guardados?.addListener(_actualizarGuardados);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recoverLostImage();
    });
  }

  @override
  void didUpdateWidget(covariant DiagnosticoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.terrenoStore != widget.terrenoStore) {
      oldWidget.terrenoStore?.removeListener(_onTerrenosChanged);
      widget.terrenoStore?.addListener(_onTerrenosChanged);
    }
    if (oldWidget.apiRepository != widget.apiRepository) {
      if (oldWidget.apiRepository case final DiagnosticosOffline anterior) {
        anterior.removeListener(_actualizarGuardados);
      }
      _guardados?.addListener(_actualizarGuardados);
    }
  }

  @override
  void dispose() {
    widget.terrenoStore?.removeListener(_onTerrenosChanged);
    _guardados?.removeListener(_actualizarGuardados);
    if (_ownsDiagnosisAnalyzer) {
      _diagnosisAnalyzer.close();
    }
    if (_ownsLeafValidator) {
      _leafValidator.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guardados = _guardados;
    final pendientes = guardados?.cantidadPendientes ?? 0;
    final registro = _registroLocalId == null
        ? null
        : guardados?.obtener(_registroLocalId!);
    final terrenosDisponibles = _terrenosDisponibles();
    final selectedParcelaPublicId =
        terrenosDisponibles.any(
          (terreno) => terreno.parcelaPublicId == _selectedParcelaPublicId,
        )
        ? _selectedParcelaPublicId
        : null;
    final selectedTerreno = selectedParcelaPublicId == null
        ? null
        : terrenosDisponibles.firstWhere(
            (terreno) => terreno.parcelaPublicId == selectedParcelaPublicId,
          );
    final hasTerminalResult =
        _diagnosisResult != null ||
        (_leafValidationResult != null && !_leafValidationResult!.isBananaLeaf);
    final currentStep = hasTerminalResult
        ? 3
        : _selectedImage != null
        ? 2
        : 1;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppSectionHeader(
            title: 'Diagnóstico',
            user:
                widget.authenticatedUser ??
                const AuthenticatedUser(
                  username: 'agrovida',
                  email: '',
                  names: 'AgroVida',
                  lastNames: '',
                  role: '',
                ),
            onOpenAccount: widget.onOpenAccount ?? () {},
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                if (guardados != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () =>
                          mostrarDiagnosticosGuardados(context, guardados),
                      icon: const Icon(Icons.folder_outlined),
                      label: Text(switch (pendientes) {
                        0 => 'Diagnósticos guardados',
                        1 => 'Diagnósticos guardados (1 pendiente)',
                        _ => 'Diagnósticos guardados ($pendientes pendientes)',
                      }),
                    ),
                  ),
                _DiagnosisProgress(currentStep: currentStep),
                const SizedBox(height: 18),
                _DiagnosisParcelSelector(
                  terrenos: terrenosDisponibles,
                  selectedParcelaPublicId: selectedParcelaPublicId,
                  enabled: !_isUploading && !_uploadSucceeded,
                  onChanged: (value) {
                    setState(() {
                      _selectedParcelaPublicId = value;
                      _uploadMessage = null;
                    });
                  },
                ),
                const SizedBox(height: 14),
                if (_selectedImage == null) ...[
                  _CaptureCard(
                    enabled: selectedParcelaPublicId != null,
                    onCamera: () => _pickAndAnalyze(ImageSource.camera),
                    onGallery: () => _pickAndAnalyze(ImageSource.gallery),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 14),
                    _ErrorCard(message: _errorMessage!),
                  ],
                  const SizedBox(height: 14),
                  const _PhotoGuide(),
                  const SizedBox(height: 14),
                  const _PrivacyNotice(),
                ] else ...[
                  AgroVidaEntrance(
                    key: ValueKey(_selectedImage!.path),
                    child: _ImagePreview(
                      image: _selectedImage!,
                      isAnalyzing: _isAnalyzing,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_wasRecovered) ...[
                    const _RecoveredPhotoNotice(),
                    const SizedBox(height: 12),
                  ],
                  if (_errorMessage != null)
                    _ErrorCard(message: _errorMessage!)
                  else ...[
                    if (_qualityResult != null) ...[
                      if (_diagnosisResult != null &&
                          _qualityResult!.isAcceptable)
                        _QualityChecksSummary(result: _qualityResult!)
                      else
                        _QualityResultCard(result: _qualityResult!),
                    ],
                    if (_leafValidationResult != null) ...[
                      const SizedBox(height: 12),
                      _LeafValidationCard(
                        result: _leafValidationResult!,
                        fallbackCompleted: _usedFallbackAnalysis,
                        isAnalyzing: _isAnalyzing,
                        onTryFallback:
                            !_leafValidationResult!.isBananaLeaf &&
                                !_usedFallbackAnalysis
                            ? _confirmAndRunFallback
                            : null,
                      ),
                    ],
                    if (_diagnosisResult != null) ...[
                      const SizedBox(height: 12),
                      AgroVidaEntrance(
                        child: _DiagnosisResultCard(
                          result: _diagnosisResult!,
                          isFallback: _usedFallbackAnalysis,
                        ),
                      ),
                    ],
                    if (_diagnosisResult != null &&
                        _leafValidationResult?.isBananaLeaf == true) ...[
                      const SizedBox(height: 12),
                      _DiagnosisSaveCard(
                        selectedTerreno: selectedTerreno,
                        isUploading: _isUploading,
                        uploadSucceeded: _uploadSucceeded,
                        message: registro?.estado.etiqueta ?? _uploadMessage,
                        guardadoLocal: guardados != null,
                        onSave: _saveDiagnosis,
                      ),
                    ],
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isAnalyzing || _isUploading
                              ? null
                              : () => _pickAndAnalyze(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Galería'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isAnalyzing || _isUploading
                              ? null
                              : () => _pickAndAnalyze(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Otra foto'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _PrivacyNotice(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndAnalyze(ImageSource source) async {
    if ((_selectedParcelaPublicId?.trim() ?? '').isEmpty) {
      setState(() {
        _errorMessage =
            'Selecciona primero el lote donde se realizó el diagnóstico.';
      });
      return;
    }
    try {
      // Gallery images may already be compressed by the operating system.
      // Preserve their original bytes so the quality check does not confuse
      // recompression artifacts or resampling with a lack of sharpness.
      final image = source == ImageSource.gallery
          ? await _imagePicker.pickImage(source: source)
          : await _imagePicker.pickImage(
              source: source,
              imageQuality: 92,
              maxWidth: 1920,
            );
      if (image == null || !mounted) return;
      await _analyzeImage(
        image,
        origin: source == ImageSource.camera ? 'CAMARA' : 'GALERIA',
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      final permissionDenied =
          error.code.toLowerCase().contains('denied') ||
          error.code.toLowerCase().contains('permission');
      setState(() {
        _isAnalyzing = false;
        _errorMessage = permissionDenied
            ? 'AgroVida necesita permiso para acceder a la cámara o a tus fotografías. Puedes habilitarlo desde los ajustes del teléfono.'
            : 'No se pudo abrir la fotografía. Inténtalo nuevamente.';
      });
    } on FileSystemException {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage =
            'La fotografía ya no está disponible. Selecciona otra imagen.';
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage =
            'El archivo seleccionado no es una fotografía válida. Intenta con otra imagen.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage =
            'No se pudo revisar la fotografía. Inténtalo nuevamente.';
      });
    }
  }

  Future<void> _recoverLostImage() async {
    final recovered = await widget.lostImageRecovery.recover(_imagePicker);
    if (!mounted || recovered.isEmpty) return;
    if (recovered.image != null) {
      try {
        await _analyzeImage(
          recovered.image!,
          wasRecovered: true,
          origin: 'RECUPERADA',
        );
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _isAnalyzing = false;
          _errorMessage =
              'La fotografía recuperada no es válida. Puedes tomar una nueva.';
        });
      }
    } else {
      setState(() {
        _isAnalyzing = false;
        _errorMessage = recovered.errorMessage;
      });
    }
  }

  Future<void> _analyzeImage(
    XFile image, {
    bool wasRecovered = false,
    required String origin,
  }) async {
    setState(() {
      _selectedImage = image;
      _qualityResult = null;
      _diagnosisResult = null;
      _leafValidationResult = null;
      _errorMessage = null;
      _uploadMessage = null;
      _registroLocalId = null;
      _isAnalyzing = true;
      _isUploading = false;
      _uploadSucceeded = false;
      _wasRecovered = wasRecovered;
      _usedFallbackAnalysis = false;
      _imageOrigin = origin;
      _capturedAt = DateTime.now();
    });

    final bytes = await image.readAsBytes();
    final qualityResult = await widget.qualityAnalyzer.analyze(bytes);
    if (!mounted) return;
    setState(() => _qualityResult = qualityResult);
    if (!qualityResult.isAcceptable) {
      setState(() => _isAnalyzing = false);
      return;
    }

    final leafValidationResult = await _leafValidator.validate(bytes);
    if (!mounted) return;
    setState(() => _leafValidationResult = leafValidationResult);
    if (!leafValidationResult.isBananaLeaf) {
      setState(() => _isAnalyzing = false);
      return;
    }

    final diagnosisResult = await _diagnosisAnalyzer.analyze(bytes);
    if (!mounted) return;
    setState(() {
      _diagnosisResult = diagnosisResult;
      _isAnalyzing = false;
    });
  }

  Future<void> _confirmAndRunFallback() async {
    final image = _selectedImage;
    final validation = _leafValidationResult;
    if (image == null ||
        validation == null ||
        validation.isBananaLeaf ||
        _isAnalyzing ||
        _usedFallbackAnalysis) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.fact_check_outlined),
        title: const Text('¿Es una hoja de banano?'),
        content: const Text(
          'La validación automática no pudo confirmarla. Continúa únicamente '
          'si reconoces que la fotografía sí muestra una hoja de banano. El '
          'resultado se presentará como orientativo y no concluyente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('diagnosis-fallback-confirm-button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, analizar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
      _uploadMessage = null;
    });
    try {
      final bytes = await image.readAsBytes();
      final rawResult = await _diagnosisAnalyzer.analyze(bytes);
      if (!mounted || image.path != _selectedImage?.path) return;
      setState(() {
        _diagnosisResult = BananaDiagnosisResult(
          label: BananaDiagnosisLabel.noConcluyente,
          predictedLabel: rawResult.predictedLabel,
          confidence: rawResult.confidence,
          probabilities: rawResult.probabilities,
          modelVersion: rawResult.modelVersion,
          elapsed: rawResult.elapsed,
        );
        _usedFallbackAnalysis = true;
        _isAnalyzing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _errorMessage =
            'No se pudo completar el análisis alternativo. Intenta con otra fotografía.';
      });
    }
  }

  List<Terreno> _terrenosDisponibles() {
    final unique = <String, Terreno>{};
    for (final terreno in widget.terrenoStore?.terrenos ?? const <Terreno>[]) {
      final publicId = terreno.parcelaPublicId.trim();
      if (publicId.isNotEmpty) unique[publicId] = terreno;
    }
    final terrenos = unique.values.toList(growable: false);
    terrenos.sort(
      (first, second) =>
          first.nombre.toLowerCase().compareTo(second.nombre.toLowerCase()),
    );
    return terrenos;
  }

  void _onTerrenosChanged() {
    if (!mounted) return;
    final selectedId = _selectedParcelaPublicId;
    final stillExists =
        selectedId == null ||
        _terrenosDisponibles().any(
          (terreno) => terreno.parcelaPublicId == selectedId,
        );
    setState(() {
      if (!stillExists) _selectedParcelaPublicId = null;
    });
  }

  Future<void> _saveDiagnosis() async {
    if (_isUploading || _uploadSucceeded) return;
    final repository = widget.apiRepository;
    final user = widget.authenticatedUser;
    final image = _selectedImage;
    final diagnosis = _diagnosisResult;
    final leafValidation = _leafValidationResult;
    final parcelaPublicId = _selectedParcelaPublicId?.trim() ?? '';
    final parcela = _terrenosDisponibles()
        .where((terreno) => terreno.parcelaPublicId.trim() == parcelaPublicId)
        .firstOrNull;

    if (repository == null) {
      setState(() {
        _uploadMessage =
            'El servicio para guardar diagnósticos no está disponible.';
      });
      return;
    }
    if (user == null || user.workerPublicId.trim().isEmpty) {
      setState(() {
        _uploadMessage =
            'La sesión no tiene el identificador del trabajador. Vuelve a iniciar sesión.';
      });
      return;
    }
    if (parcela == null) {
      setState(
        () => _uploadMessage = 'Selecciona la parcela de esta fotografía.',
      );
      return;
    }
    if (image == null || diagnosis == null || leafValidation == null) return;

    setState(() {
      _isUploading = true;
      _uploadMessage = null;
    });
    try {
      final result = await repository.crear(
        DiagnosticoUpload(
          workerPublicId: user.workerPublicId,
          parcelaPublicId: parcelaPublicId,
          parcelaNombre: parcela.nombre,
          imagePath: image.path,
          imageName: image.name,
          origin: _imageOrigin,
          capturedAt: _capturedAt ?? DateTime.now(),
          diagnosis: diagnosis,
          leafValidation: leafValidation,
          confidenceThreshold: TfliteBananaDiagnosisService.confidenceThreshold,
        ),
      );
      if (!mounted || !identical(widget.apiRepository, repository)) return;
      setState(() {
        _uploadSucceeded = result.isSuccess;
        _uploadMessage = result.message;
        _registroLocalId = result.registroLocalId;
      });
    } on Exception {
      if (mounted) {
        setState(() => _uploadMessage = 'No se pudo guardar el diagnóstico.');
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }
}
