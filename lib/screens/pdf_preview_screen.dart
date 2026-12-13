import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';

class PdfPreviewScreen extends StatefulWidget {
  final AppState appState;
  const PdfPreviewScreen({super.key, required this.appState});

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await ExportService.sharePdf(widget.appState);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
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
            TextButton.icon(
              icon: const Icon(Icons.ios_share, size: 18),
              label: const Text('Share'),
              onPressed: _share,
            ),
        ],
      ),
      body: PdfPreview(
        build: (_) => ExportService.buildPdfBytes(widget.appState),
        canChangeOrientation: false,
        canChangePageFormat: false,
        allowSharing: false, // Handled cleanly by AppBar Share button
        allowPrinting: true,
        pdfFileName: 'Diamond_Lot_Calc_Report.pdf',
      ),
    );
  }
}

