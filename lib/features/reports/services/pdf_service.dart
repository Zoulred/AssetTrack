// ignore: unused_import
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'report_service.dart';

Future<void> buildAndShowPdf(ReportData data,
    {DateTime? from, DateTime? to}) async {
  final pdf = pw.Document();

  pdf.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    build: (ctx) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Assetttracker',
                style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue700)),
            pw.Text('Smart Device Inventory Management System',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('Inventory Report',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.Text(DateFormat('MMM dd, yyyy HH:mm').format(DateTime.now()),
                style: const pw.TextStyle(fontSize: 10)),
          ]),
        ],
      ),
      pw.Divider(),
      pw.SizedBox(height: 12),
      pw.Text('Report Period',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
      pw.Text(
        (from == null && to == null)
            ? 'All time'
            : '${from != null ? DateFormat('MMM dd, yyyy').format(from) : 'Start'} — '
              '${to != null ? DateFormat('MMM dd, yyyy').format(to) : 'Present'}',
        style: const pw.TextStyle(fontSize: 10),
      ),
      pw.SizedBox(height: 16),
      pw.Text('Inventory Summary',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
      pw.SizedBox(height: 8),
      pw.TableHelper.fromTextArray(
        headers: ['Metric', 'Count'],
        data: [
          ['Total Devices', '${data.total}'],
          ['Active', '${data.active}'],
          ['Under Maintenance', '${data.maintenance}'],
          ['Inactive', '${data.inactive}'],
          ['Disposed', '${data.disposed}'],
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold,
            color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
        cellAlignment: pw.Alignment.centerLeft,
      ),
      pw.SizedBox(height: 16),
      pw.Text('Device Category Distribution',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
      pw.SizedBox(height: 8),
      pw.TableHelper.fromTextArray(
        headers: ['Category', 'Count'],
        data: data.categories.entries
            .map((e) => [e.key, '${e.value}']).toList(),
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold,
            color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
      ),
      pw.SizedBox(height: 16),
      pw.Text('Devices',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
      pw.SizedBox(height: 8),
      pw.TableHelper.fromTextArray(
        headers: ['Asset ID', 'Name', 'Category', 'Brand', 'Status', 'Location'],
        data: data.devices.map((d) => [
          d.assetId, d.deviceName, d.category ?? '-', d.brand ?? '-',
          d.status ?? '-', d.location ?? '-'
        ]).toList(),
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold,
            color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
        cellStyle: const pw.TextStyle(fontSize: 9),
      ),
      pw.SizedBox(height: 16),
      pw.Text('Maintenance Summary',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
      pw.SizedBox(height: 8),
      data.maintenanceSummary.isEmpty
          ? pw.Text('No maintenance records in range')
          : pw.TableHelper.fromTextArray(
              headers: ['Type', 'Count'],
              data: data.maintenanceSummary.entries
                  .map((e) => [e.key, '${e.value}']).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.blue700),
            ),
      pw.SizedBox(height: 16),
      pw.Divider(),
      pw.Center(
        child: pw.Text('Assetttracker © ${DateTime.now().year}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ),
    ],
  ));

  await Printing.layoutPdf(onLayout: (format) async => pdf.save());
}