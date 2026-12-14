import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../models/lot_models.dart';
import '../services/excel_service.dart';
import '../state/app_state.dart';

class PdfPreviewScreen extends StatefulWidget {
  final AppState appState;
  final List<SavedLotSheet>? targetSheets;
  const PdfPreviewScreen({
    super.key,
    required this.appState,
    this.targetSheets,
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  bool _sharing = false;

  Future<void> _share(BuildContext anchorCtx) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final path = await ExcelService.sharePdf(
        anchorCtx,
        widget.appState,
        sheets: widget.targetSheets,
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF saved:\n$path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF share failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close Preview',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('PDF Preview'),
        actions: [
          Builder(
            builder: (btnCtx) => TextButton.icon(
              icon: _sharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share, size: 18),
              label: const Text('Share / Save'),
              onPressed: _sharing ? null : () => _share(btnCtx),
            ),
          ),
        ],
      ),
      body: PdfPreview(
        build: (_) => ExcelService.buildPdfBytesForSheets(
          widget.targetSheets ?? [widget.appState.activeSheet],
          widget.appState.settings,
        ),
        canChangeOrientation: false,
        canChangePageFormat: false,
        allowSharing: false,
        allowPrinting: true,
        pdfFileName: 'Diamond_Lot_Report.pdf',
      ),
    );
  }
}

