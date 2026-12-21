import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/providers.dart';

const feedbackKinds = {
  'BUG': 'Error',
  'IDEA': 'Mejora',
  'QUESTION': 'Consulta',
};
const feedbackStates = {
  'OPEN': 'Recibido',
  'REVIEW': 'En revisión',
  'PLANNED': 'Planificado',
  'DONE': 'Resuelto',
};

final productFeedbackProvider = Provider(
  (ref) => ProductFeedbackRepository(ref.watch(dioProvider)),
);

class FeedbackTicket {
  FeedbackTicket.fromJson(Map<String, dynamic> json)
    : id = asString(json['id']),
      title = asString(json['title']),
      description = asString(json['description']),
      screen = asString(json['screen']),
      author = asString(json['author']),
      kind = asString(json['kind']),
      status = asString(json['status']),
      response = asString(json['response']),
      created = asDateTime(json['created'])?.toLocal(),
      eta = asDateTime(json['eta']),
      hasScreenshot = json['has_screenshot'] == true;
  final String id;
  final String title;
  final String description;
  final String screen;
  final String author;
  final String kind;
  final String status;
  final String response;
  final DateTime? created;
  final DateTime? eta;
  final bool hasScreenshot;
}

typedef FeedbackInbox = ({bool canManage, List<FeedbackTicket> items});

class ProductFeedbackRepository {
  ProductFeedbackRepository(this._dio);
  final Dio _dio;
  static const _path = '/api/support/feedback/';

  Future<FeedbackInbox> list() async {
    final data = asMap((await _dio.get<dynamic>(_path)).data);
    return (
      canManage: data['can_manage'] == true,
      items: asMapList(data['items']).map(FeedbackTicket.fromJson).toList(),
    );
  }

  Future<void> submit({
    required String title,
    required String description,
    required String kind,
    required String screen,
    Uint8List? screenshot,
  }) async {
    await _dio.post<dynamic>(
      _path,
      data: FormData.fromMap({
        'title': title,
        'description': description,
        'kind': kind,
        'screen': screen,
        if (screenshot != null)
          'screenshot': MultipartFile.fromBytes(
            screenshot,
            filename: 'captura.png',
            contentType: DioMediaType('image', 'png'),
          ),
      }),
    );
  }

  Future<Uint8List> image(String id) async {
    final bytes = await _dio.get<List<int>>(
      '$_path$id/screenshot/',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(bytes.data!);
  }

  Future<void> update(
    String id, {
    required String status,
    required String response,
    required DateTime? eta,
  }) async {
    await _dio.patch<dynamic>(
      '$_path$id/',
      data: {
        'status': status,
        'response': response,
        'eta': eta?.toIso8601String().split('T').first,
      },
    );
  }
}
