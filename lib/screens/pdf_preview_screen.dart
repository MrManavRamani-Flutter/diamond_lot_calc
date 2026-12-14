import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../services/excel_service.dart';
import '../state/app_state.dart';

class PdfPreviewScreen extends StatefulWidget {
  final AppState appState;
  const PdfPreviewScreen({super.key, required this.appState});

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  bool _sharing = false;

  Future<void> _share(BuildContext anchorCtx) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final path = await ExcelService.sharePdf(anchorCtx, widget.appState);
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
          if (_sharing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Builder(
              builder: (btnCtx) => TextButton.icon(
                icon: const Icon(Icons.ios_share, size: 18),
                label: const Text('Share / Save'),
                onPressed: () => _share(btnCtx),
              ),
            ),
        ],
      ),
      body: PdfPreview(
        build: (_) => ExcelService.buildPdfBytes(widget.appState),
        canChangeOrientation: false,
        canChangePageFormat: false,
        allowSharing: false,
        allowPrinting: true,
        pdfFileName: 'Diamond_Lot_Report.pdf',
      ),
    );
  }
}

