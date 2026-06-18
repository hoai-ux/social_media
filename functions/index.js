const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

// Lắng nghe khi có một tín hiệu gọi mới được tạo ra
// LƯU Ý: Đổi 'call_signals' thành đúng tên bảng mà hàm _chatService.sendCallSignal của bạn đang lưu data
exports.sendCallNotification = functions.firestore
    .document('call_signals/{signalId}') 
    .onCreate(async (snap, context) => {
        const callData = snap.data();

        // 1. Lấy ID của người nhận cuộc gọi
        const receiverID = callData.receiverID; 
        
        // 2. Chạy vào bảng 'users' để tìm fcmToken của người này
        const userDoc = await admin.firestore().collection('users').doc(receiverID).get();
        
        if (!userDoc.exists) {
            console.log('Không tìm thấy thông tin user:', receiverID);
            return null;
        }

        const fcmToken = userDoc.data().fcmToken;
        if (!fcmToken) {
            console.log('User chưa có fcmToken (chưa đăng nhập hoặc chưa mở app bao giờ):', receiverID);
            return null;
        }

        // 3. Đóng gói thông điệp (Payload) gửi xuống app
        const payload = {
            token: fcmToken,
            data: {
                type: 'call',
                roomID: callData.roomID || context.params.signalId,
                callerName: callData.callerName || 'Người dùng',
                callerAvatar: callData.callerAvatar || '',
                isVideo: callData.isVideo ? 'true' : 'false',
            },
            android: {
                priority: 'high',
            },
            apns: {
                payload: {
                    aps: {
                        'content-available': 1,
                    }
                },
                headers: {
                    'apns-priority': '10',
                }
            }
        };

        // 4. Bắn thông báo!
        try {
            await admin.messaging().send(payload);
            console.log('Đã bắn tín hiệu gọi thành công đến', receiverID);
        } catch (error) {
            console.error('Lỗi khi bắn tín hiệu gọi:', error);
        }
    });