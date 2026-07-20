/// Normalizes backend Prisma/camelCase payloads into consistent maps for UI.
class ResponseNormalizer {
  static Map<String, dynamic> asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  static List<Map<String, dynamic>> extractList(
    dynamic data,
    List<String> keys,
  ) {
    if (data is List) {
      return data.map(asMap).where((m) => m.isNotEmpty).toList();
    }
    if (data is Map) {
      for (final key in keys) {
        final value = data[key];
        if (value is List) {
          return value.map(asMap).where((m) => m.isNotEmpty).toList();
        }
      }
    }
    return [];
  }

  static String str(dynamic value, [String fallback = '']) =>
      value?.toString() ?? fallback;

  static int integer(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    return int.tryParse(str(value)) ?? fallback;
  }

  static Map<String, dynamic> normalizeDonationOffer(
    Map<String, dynamic> raw,
  ) {
    final donor = asMap(raw['donor']);
    final user = asMap(donor['user']);
    return {
      ...raw,
      'offerId': raw['OfferId'] ?? raw['offerId'] ?? raw['id'],
      'status': str(raw['Status'] ?? raw['status'], 'pending').toLowerCase(),
      'donorName': user['FullName'] ??
          user['fullName'] ??
          donor['FullName'] ??
          donor['fullName'] ??
          'Donor',
      'bloodType': donor['BloodType'] ??
          donor['bloodType'] ??
          raw['bloodType'] ??
          '-',
      'phone':
          user['Phone'] ?? user['phone'] ?? donor['Phone'] ?? donor['phone'] ?? '',
      'createdAt': raw['CreatedAt'] ?? raw['createdAt'],
    };
  }

  static Map<String, dynamic> normalizeBooking(Map<String, dynamic> raw) {
    final gainer = asMap(raw['gainer']);
    final user = asMap(gainer['user']);
    return {
      ...raw,
      'requestId': raw['RequestId'] ?? raw['requestId'] ?? raw['id'],
      'status': str(raw['Status'] ?? raw['status'], 'pending').toLowerCase(),
      'bloodType': raw['BloodType'] ?? raw['bloodType'] ?? '-',
      'units': raw['Units'] ?? raw['units'] ?? 0,
      'gainerName':
          user['FullName'] ?? user['fullName'] ?? raw['gainerName'] ?? 'Gainer',
      'phone': user['Phone'] ?? user['phone'] ?? '',
      'createdAt': raw['RequestDate'] ?? raw['createdAt'],
    };
  }

  static Map<String, dynamic> normalizePayment(Map<String, dynamic> raw) {
    final user = asMap(raw['user']);
    final payer = asMap(raw['payer']);
    final donor = asMap(raw['donor']);
    return {
      ...raw,
      'amount': raw['Amount'] ?? raw['amount'] ?? 0,
      'provider':
          raw['PaymentProvider'] ?? raw['provider'] ?? raw['paymentProvider'] ?? '-',
      'transactionId':
          raw['TransactionId'] ?? raw['transactionId'] ?? raw['txnId'] ?? '',
      'createdAt': raw['PaymentDate'] ?? raw['createdAt'] ?? raw['date'],
      'status': str(raw['Status'] ?? raw['status'], 'completed'),
      'payerName': user['FullName'] ??
          user['fullName'] ??
          payer['FullName'] ??
          payer['fullName'] ??
          donor['FullName'] ??
          donor['fullName'] ??
          raw['FullName'] ??
          raw['fullName'] ??
          raw['PayerName'] ??
          raw['payerName'] ??
          raw['name'] ??
          raw['Name'] ??
          '',
    };
  }

  static Map<String, dynamic> normalizeNotification(Map<String, dynamic> raw) {
    return {
      ...raw,
      'id': raw['NotificationId'] ?? raw['id'],
      'title': raw['Title'] ?? raw['title'] ?? 'Notification',
      'message': raw['Message'] ?? raw['message'] ?? '',
      'isRead': raw['IsRead'] ?? raw['isRead'] ?? false,
      'createdAt': raw['CreatedAt'] ?? raw['createdAt'],
    };
  }

  static Map<String, dynamic> normalizeInventoryItem(Map<String, dynamic> raw) {
    return {
      ...raw,
      'bloodType': raw['BloodType'] ?? raw['bloodType'] ?? '-',
      'units': raw['Units'] ?? raw['units'] ?? raw['quantity'] ?? 0,
      'inventoryId': raw['InventoryId'] ?? raw['inventoryId'],
    };
  }

  static Map<String, dynamic> normalizeProfile(Map<String, dynamic> raw) {
    final org = asMap(raw['organization']);
    return {
      ...raw,
      'userId': raw['userId'] ?? raw['UserId'] ?? raw['id'],
      'fullName': raw['fullName'] ?? raw['FullName'],
      'email': raw['email'] ?? raw['Email'],
      'phone': raw['phone'] ?? raw['Phone'],
      'profileImage': raw['profileImage'] ?? raw['ProfileImage'],
      'organization': {
        ...org,
        'organizationName':
            org['organizationName'] ?? org['OrganizationName'],
        'location': org['location'] ?? org['Location'],
        'contact': org['contact'] ?? org['Contact'],
        'latitude': org['latitude'] ?? org['Latitude'],
        'longitude': org['longitude'] ?? org['Longitude'],
      },
    };
  }
}
