import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/image_upload.dart';
import '../utils/response_normalizer.dart';

/// Single source for API URLs and all HTTP calls.
class ApiConfig {
  ApiConfig._();

  /// Matches mobile `frontend/config/api.ts`. Override for local dev:
  /// `flutter run --dart-define=API_BASE_URL=http://localhost:8000`
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue:
        'https://himanshu-kumar-sharma-bloodbuddy-app.onrender.com',
  );

  // ── Endpoint URLs (private) ───────────────────────────────────────────────

  static const String _loginUrl = '$baseUrl/api/users/login';
  static const String _registerUrl = '$baseUrl/api/users/register';
  static const String _verifyOtpUrl = '$baseUrl/api/users/verify-otp';
  static const String _resendOtpUrl = '$baseUrl/api/users/resend-otp';
  static const String _forgotPasswordUrl = '$baseUrl/api/users/forgot-password';
  static const String _resetPasswordUrl = '$baseUrl/api/users/reset-password';
  static const String _profileUrl = '$baseUrl/api/users/profile';

  static const String _addInventoryUrl =
      '$baseUrl/api/organizations/add-inventory';
  static const String _getInventoryUrl =
      '$baseUrl/api/organizations/get-inventory';
  static const String _updateInventoryUrl =
      '$baseUrl/api/organizations/update-inventory-units';
  static const String _getInventoryHistoryUrl =
      '$baseUrl/api/organizations/get-inventory-history';

  static const String _getOrgRequestsUrl =
      '$baseUrl/api/donations/organization/requests';
  static const String _getOrgConfirmedUrl =
      '$baseUrl/api/donations/organization/confirmed';

  static String _userBookingsUrl(String userId) =>
      '$baseUrl/api/requests/user/$userId';
  static String _approveBookingUrl(int requestId) =>
      '$baseUrl/api/bookings/approve/$requestId';
  static String _rejectBookingUrl(int requestId) =>
      '$baseUrl/api/bookings/reject/$requestId';
  static String _markPaidBookingUrl(int requestId) =>
      '$baseUrl/api/bookings/mark-paid/$requestId';

  static const String _organizationsUrl = '$baseUrl/api/organizations';
  static const String _createCampaignUrl = '$baseUrl/api/campaigns/create';
  static const String _myCampaignsUrl = '$baseUrl/api/campaigns/my-campaigns';
  static const String _campaignInvitationsUrl =
      '$baseUrl/api/campaigns/invitations';
  static String _campaignReportUrl(String id) =>
      '$baseUrl/api/campaigns/$id/report';
  static String _respondInvitationUrl(String id) =>
      '$baseUrl/api/campaigns/invitations/$id/respond';
  static String _campaignAttendeesUrl(String id) =>
      '$baseUrl/api/campaigns/$id/attendees';

  static const String _notificationsUrl = '$baseUrl/api/notifications/all';
  static String _markNotificationReadUrl(String id) =>
      '$baseUrl/api/notifications/mark-read/$id';
  static String _deleteNotificationUrl(String id) =>
      '$baseUrl/api/notifications/$id';

  static const String _chatContactsUrl = '$baseUrl/api/chat/contacts';
  static String _chatMessagesUrl(String contactId) =>
      '$baseUrl/api/chat/messages/$contactId';
  static const String _chatSendUrl = '$baseUrl/api/chat/send';

  static const String _paymentHistoryUrl = '$baseUrl/api/payments/history';

  static String _deleteInventoryUrl(String bloodType) =>
      '$baseUrl/api/organizations/delete-inventory/$bloodType';
  static String _updateDonationStatusUrl(int offerId) =>
      '$baseUrl/api/donations/update-status/$offerId';
  static String _profileByIdUrl(String userId) =>
      '$baseUrl/api/users/profile/$userId';

  // ── HTTP helpers ──────────────────────────────────────────────────────────

  static Future<String?> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('authToken');
  }

  static Future<String> currentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataStr = prefs.getString('userData');
    if (userDataStr == null) return '';
    final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
    return (userData['userId'] ?? userData['id'] ?? userData['UserId'] ?? '')
        .toString();
  }

  static Future<Map<String, String>> _authHeaders({bool json = true}) async {
    final t = await _token();
    return {
      if (json) 'Content-Type': 'application/json',
      if (t != null && t.isNotEmpty) 'Authorization': 'Bearer $t',
    };
  }

  static dynamic _handle(http.Response response) {
    dynamic data;
    try {
      data = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      data = response.body;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }
    final message = data is Map
        ? (data['message'] ?? data['error'] ?? 'Request failed')
        : 'Request failed (${response.statusCode})';
    throw Exception(message);
  }

  static Future<dynamic> _get(String url) async {
    final response =
        await http.get(Uri.parse(url), headers: await _authHeaders());
    return _handle(response);
  }

  static Future<dynamic> _post(String url, {Object? body}) async {
    final response = await http.post(
      Uri.parse(url),
      headers: await _authHeaders(),
      body: body == null ? null : jsonEncode(body),
    );
    return _handle(response);
  }

  static Future<dynamic> _patch(String url, {Object? body}) async {
    final response = await http.patch(
      Uri.parse(url),
      headers: await _authHeaders(),
      body: body == null ? null : jsonEncode(body),
    );
    return _handle(response);
  }

  static Future<dynamic> _delete(String url) async {
    final response =
        await http.delete(Uri.parse(url), headers: await _authHeaders());
    return _handle(response);
  }

  static Future<http.Response> _postPublic(String url, Object body) async {
    return http.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final response = await _postPublic(_loginUrl, {
      'email': email,
      'password': password,
    });
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Login failed');
    }
    return data;
  }

  static Future<void> registerOrganization({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String organizationName,
    required String location,
    required String contact,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _postPublic(_registerUrl, {
      'role': 'organization',
      'fullName': fullName,
      'email': email,
      'password': password,
      'phone': phone,
      'organizationName': organizationName,
      'location': location,
      'contact': contact,
      'latitude': latitude,
      'longitude': longitude,
      'Latitude': latitude,
      'Longitude': longitude,
    });
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(data['message'] ?? 'Registration failed');
    }
  }

  static Future<Map<String, dynamic>> verifyOtpCode({
    required String email,
    required String code,
  }) async {
    final response = await _postPublic(_verifyOtpUrl, {
      'email': email,
      'code': code,
    });
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Invalid OTP. Please try again.');
    }
    return data;
  }

  static Future<void> resendOtpCode({required String email}) async {
    final response = await _postPublic(_resendOtpUrl, {'email': email});
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to resend OTP');
    }
  }

  static Future<void> sendForgotPasswordOtp({required String email}) async {
    final response = await _postPublic(_forgotPasswordUrl, {'email': email});
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to send reset email');
    }
  }

  static Future<void> resetPasswordWithOtp({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final response = await _postPublic(_resetPasswordUrl, {
      'email': email,
      'code': code,
      'newPassword': newPassword,
    });
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to reset password');
    }
  }

  static Future<void> uploadOrganizationLogo({
    required String userId,
    required String token,
    required String filePath,
  }) async {
    final request = http.MultipartRequest('PUT', Uri.parse(_profileUrl));
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['userId'] = userId;
    request.files.add(
      await ImageUploadHelper.multipartFile('profileImage', filePath),
    );
    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception(
        ImageUploadHelper.parseUploadError(
          body,
          'Failed to upload organization logo',
        ),
      );
    }
  }

  // ── Inventory ───────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getInventory() async {
    final data = await _get(_getInventoryUrl);
    return ResponseNormalizer.extractList(
      data,
      ['inventory', 'data', 'items'],
    ).map(ResponseNormalizer.normalizeInventoryItem).toList();
  }

  static Future<void> addInventory(String bloodType, int units) async {
    await _post(_addInventoryUrl,
        body: {'bloodType': bloodType, 'units': units});
  }

  static Future<void> updateInventory(String bloodType, int units) async {
    await _patch(_updateInventoryUrl,
        body: {'bloodType': bloodType, 'units': units});
  }

  static Future<void> deleteInventory(String bloodType) async {
    await _delete(_deleteInventoryUrl(bloodType));
  }

  static Future<List<Map<String, dynamic>>> getInventoryHistory() async {
    final data = await _get(_getInventoryHistoryUrl);
    return ResponseNormalizer.extractList(
      data,
      ['history', 'data', 'items'],
    );
  }

  // ── Donations ─────────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getDonationRequests() async {
    final data = await _get(_getOrgRequestsUrl);
    return ResponseNormalizer.extractList(
      data,
      ['offers', 'requests', 'donations', 'data'],
    ).map(ResponseNormalizer.normalizeDonationOffer).toList();
  }

  static Future<List<Map<String, dynamic>>> getConfirmedDonations() async {
    final data = await _get(_getOrgConfirmedUrl);
    return ResponseNormalizer.extractList(
      data,
      ['offers', 'donations', 'confirmed', 'data'],
    ).map(ResponseNormalizer.normalizeDonationOffer).toList();
  }

  static Future<void> updateDonationStatus(
    int offerId, {
    required String status,
    String? donationDate,
  }) async {
    await _patch(
      _updateDonationStatusUrl(offerId),
      body: {
        'status': status,
        if (donationDate != null) 'donationDate': donationDate,
      },
    );
  }

  // ── Bookings ──────────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getBookings(String userId) async {
    final data = await _get(_userBookingsUrl(userId));
    return ResponseNormalizer.extractList(
      data,
      ['requests', 'bookings', 'data'],
    ).map(ResponseNormalizer.normalizeBooking).toList();
  }

  static Future<void> approveBooking(int requestId) async {
    await _patch(_approveBookingUrl(requestId));
  }

  static Future<void> rejectBooking(int requestId) async {
    await _patch(_rejectBookingUrl(requestId));
  }

  static Future<void> markBookingPaid(int requestId) async {
    await _patch(_markPaidBookingUrl(requestId), body: {'paymentMethod': 'cash'});
  }

  static Future<List<Map<String, dynamic>>> getOrganizations() async {
    final data = await _get(_organizationsUrl);
    final list = data is Map ? (data['organizations'] ?? data['data'] ?? []) : (data is List ? data : []);
    return List<Map<String, dynamic>>.from(list as List? ?? []);
  }

  // ── Campaigns ─────────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getMyCampaigns() async {
    final data = await _get(_myCampaignsUrl);
    final list = data is Map ? (data['campaigns'] ?? []) : data;
    return List<Map<String, dynamic>>.from(list as List? ?? []);
  }

  static Future<List<Map<String, dynamic>>> getCampaignAttendees(String campaignId) async {
    final data = await _get(_campaignAttendeesUrl(campaignId));
    final list = data is Map ? (data['attendees'] ?? data['data'] ?? []) : (data is List ? data : []);
    return List<Map<String, dynamic>>.from(list as List? ?? []);
  }

  static Future<Map<String, dynamic>> getCampaignReport(String campaignId) async {
    final data = await _get(_campaignReportUrl(campaignId));
    if (data is Map && data['report'] is Map) {
      return Map<String, dynamic>.from(data['report'] as Map);
    }
    return Map<String, dynamic>.from(data is Map ? data : {});
  }

  static Future<List<Map<String, dynamic>>> getCampaignInvitations() async {
    final data = await _get(_campaignInvitationsUrl);
    final list = data is Map ? (data['invitations'] ?? data['data'] ?? []) : data;
    return List<Map<String, dynamic>>.from(list as List? ?? []);
  }

  static Future<void> respondInvitation(String id, bool accept) async {
    await _post(_respondInvitationUrl(id),
        body: {'status': accept ? 'accepted' : 'rejected'});
  }

  static Future<void> createCampaign({
    required String title,
    required String description,
    required String location,
    required DateTime startDate,
    required DateTime endDate,
    int? targetAttendees,
    int? targetUnits,
    double? latitude,
    double? longitude,
    String? posterPath,
    bool isCollaborative = false,
    List<int> collaboratorOrganizationIds = const [],
  }) async {
    final token = await _token();
    final request =
        http.MultipartRequest('POST', Uri.parse(_createCampaignUrl));
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['location'] = location;
    request.fields['startDate'] = startDate.toUtc().toIso8601String();
    request.fields['endDate'] = endDate.toUtc().toIso8601String();
    request.fields['isCollaborativeCampaign'] = isCollaborative ? 'true' : 'false';
    request.fields['collaboratorOrganizationIds'] = jsonEncode(collaboratorOrganizationIds);
    if (targetAttendees != null) {
      request.fields['targetAttendees'] = '$targetAttendees';
    }
    if (targetUnits != null) {
      request.fields['targetUnits'] = '$targetUnits';
    }
    if (latitude != null) request.fields['latitude'] = '$latitude';
    if (longitude != null) request.fields['longitude'] = '$longitude';
    if (posterPath != null) {
      request.files.add(
        await ImageUploadHelper.multipartFile('poster', posterPath),
      );
    }
    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final data = jsonDecode(body) as Map<String, dynamic>?;
      throw Exception(data?['message'] ?? 'Failed to create campaign');
    }
  }

  // ── Notifications ─────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getNotifications() async {
    final data = await _get(_notificationsUrl);
    return ResponseNormalizer.extractList(
      data,
      ['notifications', 'data'],
    ).map(ResponseNormalizer.normalizeNotification).toList();
  }

  static Future<void> markNotificationRead(String id) async {
    await _patch(_markNotificationReadUrl(id));
  }

  static Future<void> deleteNotification(String id) async {
    await _delete(_deleteNotificationUrl(id));
  }

  // ── Chat ──────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getChatContacts() async {
    final data = await _get(_chatContactsUrl);
    return Map<String, dynamic>.from(data is Map ? data : {});
  }

  static Future<List<Map<String, dynamic>>> getChatMessages(
    String contactId,
  ) async {
    final data = await _get(_chatMessagesUrl(contactId));
    final list = data is Map ? (data['messages'] ?? data['data'] ?? []) : data;
    return List<Map<String, dynamic>>.from(list as List? ?? []);
  }

  static Future<void> sendChatMessage({
    required String receiverId,
    required String message,
  }) async {
    await _post(_chatSendUrl,
        body: {'receiverId': receiverId, 'message': message});
  }

  // ── Payments & profile ────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getPaymentHistory() async {
    final data = await _get(_paymentHistoryUrl);
    return ResponseNormalizer.extractList(
      data,
      ['payments', 'data'],
    ).map(ResponseNormalizer.normalizePayment).toList();
  }

  static Future<Map<String, dynamic>> getProfile(String userId) async {
    final data = await _get(_profileByIdUrl(userId));
    final raw = data is Map ? (data['user'] ?? data) : {};
    return ResponseNormalizer.normalizeProfile(
      Map<String, dynamic>.from(raw is Map ? raw : {}),
    );
  }

  static Future<int> getUnreadNotificationCount() async {
    final items = await getNotifications();
    return items.where((n) => n['isRead'] != true).length;
  }

  static Future<void> updateOrganizationProfile({
    required String userId,
    String? fullName,
    String? phone,
    String? organizationName,
    String? location,
    String? contact,
    double? latitude,
    double? longitude,
    String? logoPath,
  }) async {
    final token = await _token();
    final request = http.MultipartRequest('PUT', Uri.parse(_profileUrl));
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields['userId'] = userId;
    if (fullName != null) request.fields['fullName'] = fullName;
    if (phone != null) request.fields['phone'] = phone;
    if (organizationName != null) {
      request.fields['organizationName'] = organizationName;
    }
    if (location != null) request.fields['location'] = location;
    if (contact != null) request.fields['contact'] = contact;
    if (latitude != null) request.fields['latitude'] = '$latitude';
    if (longitude != null) request.fields['longitude'] = '$longitude';
    if (logoPath != null) {
      request.files.add(
        await ImageUploadHelper.multipartFile('profileImage', logoPath),
      );
    }
    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception(
        ImageUploadHelper.parseUploadError(body, 'Failed to update profile'),
      );
    }
  }
}
