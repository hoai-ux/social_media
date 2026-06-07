import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:crypto/crypto.dart';

Future<String> uploadToCloudinary(FilePickerResult? filePickerResult) async {
  if (filePickerResult == null || filePickerResult.files.isEmpty) {
    print("No file selected");
    return "";
  }

  File file = File(filePickerResult.files.single.path!);

  String cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
  String fileName = file.path.split("/").last; // Lấy tên tệp gốc
  String uniqueFileName =
      "${DateTime.now().millisecondsSinceEpoch}_$fileName"; // Thêm timestamp vào tên ảnh

  var uri = Uri.parse(
    "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
  );
  var request = http.MultipartRequest("POST", uri);

  var fileBytes = await file.readAsBytes();

  var mutipartFile = http.MultipartFile.fromBytes(
    'file',
    fileBytes,
    filename: uniqueFileName,
  );

  request.files.add(mutipartFile);
  request.fields['upload_preset'] = "upload_file";

  // Send the request and await the response
  var response = await request.send();

  // Get the response as text
  var responseBody = await response.stream.bytesToString();

  // Print the response
  print(responseBody);

  if (response.statusCode == 200) {
    final Map<String, dynamic> responseData = json.decode(responseBody);
    String imageUrl = responseData['secure_url'];
    print("Upload successful!");
    return imageUrl; // Return the image URL
  } else {
    print("Upload failed with status: ${response.statusCode}");
    return ""; // Return empty string if upload failed
  }
}

Future<String?> uploadImageToCloudinary(File imageFile, String postId) async {
  String cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';

  // Lấy tên tệp từ đường dẫn
  String baseFileName = path.basename(imageFile.path);
  String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
  String fileName = 'posts_${postId}_${timestamp}_$baseFileName';

  try {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );
    var request = http.MultipartRequest('POST', uri);

    request.fields['upload_preset'] = "upload_post";
    request.fields['public_id'] = fileName;

    request.files.add(
      await http.MultipartFile.fromPath('file', imageFile.path),
    );

    final response = await request.send();

    if (response.statusCode == 200) {
      final respStr = await response.stream.bytesToString();
      final Map<String, dynamic> respData = json.decode(respStr);
      return respData['secure_url'];
    } else {
      print('Failed to upload image. Status code: ${response.statusCode}');
      return null;
    }
  } catch (e) {
    print('Exception during upload: $e');
    return null;
  }
}

Future<void> deleteFromCloudinary(String publicId) async {
  try {
    String cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    String apiKey = dotenv.env['CLOUDINARY_API_KEY'] ?? '';
    String apiSecret = dotenv.env['CLOUDINARY_API_SECRET'] ?? '';

    if (cloudName.isEmpty || apiKey.isEmpty || apiSecret.isEmpty) {
      print("Cloudinary credentials are missing.");
      return;
    }

    int timestamp = DateTime.now().microsecondsSinceEpoch ~/ 1000;

    String toSign = 'public_id=$publicId&timestamp=$timestamp$apiSecret';

    var bytes = utf8.encode(toSign);
    var digest = sha1.convert(bytes);
    String signature = digest.toString();

    var uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/raw/destroy',
    );

    var response = await http.post(
      uri,
      body: {
        'public_id': publicId,
        'timestamp': timestamp.toString(),
        'api_key': apiKey,
        'signature': signature,
      }
    );

    if (response.statusCode == 200) {
      var responseBody = jsonDecode(response.body);
      print(responseBody);
      if (responseBody['result'] == 'ok') {
        print("File delete successfully");
        return null;
      }
      else {
        print("Failed to delete the file");
        return null;
      }
    }

  } catch (e) {
    print("Error deleting media: $e");
  }
}
