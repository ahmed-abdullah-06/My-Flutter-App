import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../services/report_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

/// Renders the finished report and offers share or save/print actions.
class ReportPreviewScreen extends StatefulWidget {
  const ReportPreviewScreen({super.key, required this.report});

  final ReportData report;

  @override
  State<ReportPreviewScreen> createState() => _ReportPreviewScreenState();
}

class _ReportPreviewScreenState extends State<ReportPreviewScreen> {
  final _service = ReportService.instance;

  Uint8List? _bytes;
  Object? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _render();
  }

  Future<void> _render() async {
    setState(() {
      _loading = true;
      _error = null;
      _bytes = null;
    });
    try {
      final bytes = await _service.buildPdf(widget.report);
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _share() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    setState(() => _busy = true);
    try {
      final opened = await _service.shareReport(
        data: widget.report,
        bytes: bytes,
      );
      if (mounted && !opened) {
        _showMessage('Sharing is not available on this device.');
      }
    } catch (_) {
      if (mounted) _showMessage('Could not open the share sheet.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveOrPrint() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.printOrSaveReport(data: widget.report, bytes: bytes);
    } catch (_) {
      if (mounted) _showMessage('Could not open the save or print dialog.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final ready = _bytes != null && !_loading && _error == null;

    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: Column(
        children: [
          _SummaryBar(report: report),
          Expanded(child: _buildBody(ready)),
        ],
      ),
      bottomNavigationBar: ready
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE7ECF4))),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Save / print opens the system dialog, where you can '
                      'store the PDF or send it to a printer.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 10.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _saveOrPrint,
                            icon: const Icon(Icons.save_alt_rounded, size: 18),
                            label: const Text('Save / print'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _share,
                            icon: const Icon(Icons.ios_share_rounded, size: 18),
                            label: const Text('Share'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody(bool ready) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              'Preparing the PDF...',
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    if (_error != null || _bytes == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 42,
                color: AppColors.error,
              ),
              const SizedBox(height: 10),
              const Text(
                'The report could not be created.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Nothing was shared or saved. Try again, or go back and '
                'adjust the period.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _render,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return PdfPreview(
      build: (_) async => _bytes!,
      pdfFileName: ReportService.fileNameFor(widget.report),
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      allowPrinting: false,
      allowSharing: false,
      useActions: false,
      loadingWidget: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({required this.report});

  final ReportData report;

  @override
  Widget build(BuildContext context) {
    final counts = [
      '${report.medicines.length} medicine'
          '${report.medicines.length == 1 ? '' : 's'}',
      '${report.vitals.length} vital'
          '${report.vitals.length == 1 ? '' : 's'}',
      '${report.symptoms.length} symptom'
          '${report.symptoms.length == 1 ? '' : 's'}',
    ].join('  |  ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: AppColors.primarySoft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.picture_as_pdf_outlined,
            size: 17,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${report.profile.name}  |  '
                  '${ReportService.formatRange(report.start, report.end)}',
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  counts,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
