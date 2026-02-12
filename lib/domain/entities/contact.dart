class Contact {
  final int? id;
  final int? scanId;
  final String name;
  final String? phone;
  final String? email;
  final String? company;
  final String? jobTitle;
  final String? website;
  final String? address;

  const Contact({
    this.id,
    this.scanId,
    required this.name,
    this.phone,
    this.email,
    this.company,
    this.jobTitle,
    this.website,
    this.address,
  });

  bool get hasPhone => phone != null && phone!.isNotEmpty;
  bool get hasEmail => email != null && email!.isNotEmpty;
  bool get hasWebsite => website != null && website!.isNotEmpty;

  Contact copyWith({
    int? id,
    int? scanId,
    String? name,
    String? phone,
    String? email,
    String? company,
    String? jobTitle,
    String? website,
    String? address,
  }) {
    return Contact(
      id: id ?? this.id,
      scanId: scanId ?? this.scanId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      company: company ?? this.company,
      jobTitle: jobTitle ?? this.jobTitle,
      website: website ?? this.website,
      address: address ?? this.address,
    );
  }

  String toFormattedText() {
    final buffer = StringBuffer();
    buffer.writeln(name);
    if (jobTitle != null && jobTitle!.isNotEmpty) buffer.writeln(jobTitle);
    if (company != null && company!.isNotEmpty) buffer.writeln(company);
    if (phone != null && phone!.isNotEmpty) buffer.writeln('Tel: $phone');
    if (email != null && email!.isNotEmpty) buffer.writeln('Email: $email');
    if (website != null && website!.isNotEmpty) buffer.writeln('Web: $website');
    if (address != null && address!.isNotEmpty) buffer.writeln(address);
    return buffer.toString().trim();
  }
}
