import 'package:lens_vault/domain/entities/contact.dart';

class BusinessCardParser {
  static final _emailPattern =
      RegExp(r'[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}');

  static final _phonePattern = RegExp(
    r'(?:\+?\d{1,3}[\s\-.]?)?\(?\d{2,4}\)?[\s\-.]?\d{3,4}[\s\-.]?\d{3,4}',
  );

  static final _urlPattern = RegExp(
    r'(?:https?://)?(?:www\.)?[a-zA-Z0-9\-]+\.[a-zA-Z]{2,}(?:/\S*)?',
    caseSensitive: false,
  );

  static final _titlePatterns = RegExp(
    r'\b(?:CEO|CTO|CFO|COO|VP|Director|Manager|Engineer|Developer|Designer|'
    r'Consultant|Analyst|Architect|President|Founder|Partner|Attorney|'
    r'Specialist|Coordinator|Administrator|Executive|Officer|Head|Lead|'
    r'Sr\.|Jr\.|Senior|Junior|Associate|Principal|Chief)\b',
    caseSensitive: false,
  );

  /// Returns true if the text looks like a business card.
  static bool looksLikeBusinessCard(String text) {
    if (text.isEmpty) return false;
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();

    // Business cards typically have few lines (3-10)
    if (lines.length < 2 || lines.length > 15) return false;

    final hasEmail = _emailPattern.hasMatch(text);
    final hasPhone = _phonePattern.hasMatch(text);
    final hasTitle = _titlePatterns.hasMatch(text);

    // At least email or phone, and short text (not a document)
    final totalChars = text.replaceAll(RegExp(r'\s'), '').length;
    final isShort = totalChars < 500;

    return isShort && (hasEmail || (hasPhone && hasTitle));
  }

  /// Parses OCR text into a structured Contact.
  Contact parseBusinessCard(String ocrText) {
    final lines =
        ocrText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

    final email = _extractEmail(ocrText);
    final phone = _extractPhone(ocrText, email);
    final website = _extractWebsite(ocrText, email);
    final jobTitle = _extractJobTitle(lines);
    final name = _extractName(lines, email, phone, website, jobTitle);
    final company = _extractCompany(lines, name, email, phone, website, jobTitle);
    final address = _extractAddress(lines, name, email, phone, website, jobTitle, company);

    return Contact(
      name: name,
      phone: phone,
      email: email,
      company: company,
      jobTitle: jobTitle,
      website: website,
      address: address,
    );
  }

  String? _extractEmail(String text) {
    final match = _emailPattern.firstMatch(text);
    return match?.group(0);
  }

  String? _extractPhone(String text, String? email) {
    for (final match in _phonePattern.allMatches(text)) {
      final candidate = match.group(0)!;
      // Skip if this is part of an email
      if (email != null && email.contains(candidate)) continue;
      // Phone numbers should have at least 7 digits
      final digits = candidate.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 7) return candidate;
    }
    return null;
  }

  String? _extractWebsite(String text, String? email) {
    for (final match in _urlPattern.allMatches(text)) {
      final candidate = match.group(0)!;
      // Skip if this is part of an email
      if (email != null && email.contains(candidate)) continue;
      return candidate;
    }
    return null;
  }

  String? _extractJobTitle(List<String> lines) {
    for (final line in lines) {
      if (_titlePatterns.hasMatch(line) &&
          !_emailPattern.hasMatch(line) &&
          !_phonePattern.hasMatch(line) &&
          !_urlPattern.hasMatch(line)) {
        return line;
      }
    }
    return null;
  }

  String _extractName(List<String> lines, String? email, String? phone,
      String? website, String? jobTitle) {
    // Name is typically the first line that isn't email, phone, URL, or title
    for (final line in lines) {
      if (_isContactInfo(line, email, phone, website)) continue;
      if (line == jobTitle) continue;
      if (_looksLikeAddress(line)) continue;
      // Name lines are usually short and don't have many special chars
      if (line.length < 2 || line.length > 40) continue;
      if (RegExp(r'[0-9@#$%]').hasMatch(line)) continue;
      return line;
    }
    return 'Unknown';
  }

  String? _extractCompany(List<String> lines, String name, String? email,
      String? phone, String? website, String? jobTitle) {
    // Company is often the line after the name or before the title
    bool foundName = false;
    for (final line in lines) {
      if (line == name) {
        foundName = true;
        continue;
      }
      if (!foundName) continue;
      if (_isContactInfo(line, email, phone, website)) continue;
      if (line == jobTitle) continue;
      if (_looksLikeAddress(line)) continue;
      if (line.length < 2) continue;
      return line;
    }

    // Try deriving from email domain
    if (email != null) {
      final domain = email.split('@').last;
      final parts = domain.split('.');
      if (parts.length >= 2 && !_isCommonDomain(parts[0])) {
        return parts[0][0].toUpperCase() + parts[0].substring(1);
      }
    }

    return null;
  }

  String? _extractAddress(
      List<String> lines,
      String name,
      String? email,
      String? phone,
      String? website,
      String? jobTitle,
      String? company) {
    final addressLines = <String>[];
    for (final line in lines) {
      if (line == name || line == jobTitle || line == company) continue;
      if (_isContactInfo(line, email, phone, website)) continue;
      if (_looksLikeAddress(line)) {
        addressLines.add(line);
      }
    }
    return addressLines.isEmpty ? null : addressLines.join(', ');
  }

  bool _isContactInfo(
      String line, String? email, String? phone, String? website) {
    if (email != null && line.contains(email)) return true;
    if (phone != null && line.contains(phone)) return true;
    if (website != null && line.contains(website)) return true;
    if (_emailPattern.hasMatch(line)) return true;
    return false;
  }

  bool _looksLikeAddress(String line) {
    final lower = line.toLowerCase();
    return RegExp(
      r'\b(?:st\.?|street|ave\.?|avenue|blvd|boulevard|rd\.?|road|dr\.?|drive|'
      r'suite|ste|floor|fl|zip|postal|box|po\s+box|\d{5})\b',
      caseSensitive: false,
    ).hasMatch(lower);
  }

  bool _isCommonDomain(String domain) {
    return const {
      'gmail', 'yahoo', 'hotmail', 'outlook', 'aol', 'icloud', 'mail',
      'protonmail', 'live', 'msn',
    }.contains(domain.toLowerCase());
  }
}
