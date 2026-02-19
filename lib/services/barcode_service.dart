import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

class BarcodeResult {
  final String rawValue;
  final BarcodeType type;
  final BarcodeFormat format;

  // Type-specific fields
  final String? url;
  final String? phone;
  final String? email;
  final String? emailSubject;
  final String? emailBody;
  final String? smsMessage;
  final String? wifiSsid;
  final String? wifiPassword;
  final String? wifiEncryption;

  const BarcodeResult({
    required this.rawValue,
    required this.type,
    required this.format,
    this.url,
    this.phone,
    this.email,
    this.emailSubject,
    this.emailBody,
    this.smsMessage,
    this.wifiSsid,
    this.wifiPassword,
    this.wifiEncryption,
  });

  String get formatName {
    switch (format) {
      case BarcodeFormat.qrCode:
        return 'QR Code';
      case BarcodeFormat.ean8:
        return 'EAN-8';
      case BarcodeFormat.ean13:
        return 'EAN-13';
      case BarcodeFormat.upca:
        return 'UPC-A';
      case BarcodeFormat.upce:
        return 'UPC-E';
      case BarcodeFormat.code128:
        return 'Code 128';
      case BarcodeFormat.code39:
        return 'Code 39';
      case BarcodeFormat.code93:
        return 'Code 93';
      case BarcodeFormat.itf:
        return 'ITF';
      case BarcodeFormat.pdf417:
        return 'PDF417';
      case BarcodeFormat.aztec:
        return 'Aztec';
      case BarcodeFormat.dataMatrix:
        return 'Data Matrix';
      default:
        return 'Barcode';
    }
  }

  String get typeName {
    switch (type) {
      case BarcodeType.url:
        return 'URL';
      case BarcodeType.phone:
        return 'Phone';
      case BarcodeType.email:
        return 'Email';
      case BarcodeType.sms:
        return 'SMS';
      case BarcodeType.wifi:
        return 'Wi-Fi';
      case BarcodeType.contactInfo:
        return 'Contact';
      case BarcodeType.calendarEvent:
        return 'Calendar Event';
      case BarcodeType.geoCoordinates:
        return 'Location';
      case BarcodeType.product:
        return 'Product';
      case BarcodeType.isbn:
        return 'ISBN';
      default:
        return 'Text';
    }
  }
}

class BarcodeService {
  BarcodeScanner? _scanner;

  BarcodeScanner get _barcodeScanner {
    _scanner ??= BarcodeScanner(formats: [
      BarcodeFormat.qrCode,
      BarcodeFormat.ean8,
      BarcodeFormat.ean13,
      BarcodeFormat.upca,
      BarcodeFormat.upce,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.itf,
      BarcodeFormat.pdf417,
      BarcodeFormat.aztec,
      BarcodeFormat.dataMatrix,
    ]);
    return _scanner!;
  }

  Future<List<BarcodeResult>> scanImage(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final barcodes = await _barcodeScanner.processImage(inputImage);
      return barcodes.map(toBarcodeResult).toList();
    } catch (e) {
      return [];
    }
  }

  Future<List<BarcodeResult>> scanInputImage(InputImage inputImage) async {
    try {
      final barcodes = await _barcodeScanner.processImage(inputImage);
      return barcodes.map(toBarcodeResult).toList();
    } catch (e) {
      return [];
    }
  }

  BarcodeResult toBarcodeResult(Barcode barcode) {
    String? url;
    String? phone;
    String? email;
    String? emailSubject;
    String? emailBody;
    String? smsMessage;
    String? wifiSsid;
    String? wifiPassword;
    String? wifiEncryption;

    final value = barcode.value;
    switch (barcode.type) {
      case BarcodeType.url:
        url = (value as BarcodeUrl?)?.url;
      case BarcodeType.phone:
        phone = (value as BarcodePhone?)?.number;
      case BarcodeType.email:
        final emailVal = value as BarcodeEmail?;
        email = emailVal?.address;
        emailSubject = emailVal?.subject;
        emailBody = emailVal?.body;
      case BarcodeType.sms:
        final sms = value as BarcodeSMS?;
        phone = sms?.phoneNumber;
        smsMessage = sms?.message;
      case BarcodeType.wifi:
        final wifi = value as BarcodeWifi?;
        wifiSsid = wifi?.ssid;
        wifiPassword = wifi?.password;
        // encryptionType: 1=Open, 2=WPA, 3=WEP
        wifiEncryption = switch (wifi?.encryptionType) {
          2 => 'WPA',
          3 => 'WEP',
          1 => 'Open',
          _ => null,
        };
      default:
        break;
    }

    return BarcodeResult(
      rawValue: barcode.rawValue ?? '',
      type: barcode.type,
      format: barcode.format,
      url: url,
      phone: phone,
      email: email,
      emailSubject: emailSubject,
      emailBody: emailBody,
      smsMessage: smsMessage,
      wifiSsid: wifiSsid,
      wifiPassword: wifiPassword,
      wifiEncryption: wifiEncryption,
    );
  }

  Future<void> dispose() async {
    await _scanner?.close();
    _scanner = null;
  }
}
