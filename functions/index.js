const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
admin.initializeApp();

// 1. Study Circle Group Message Push
exports.notifyCircleMessage = onDocumentCreated(
  "studyCircles/{circleId}/messages/{messageId}",
  async (event) => {
    const msg = event.data?.data();
    if (!msg) return;

    const circleId = event.params.circleId;
    const circleSnap = await admin.firestore().doc(`studyCircles/${circleId}`).get();
    const circle = circleSnap.data();
    if (!circle || !Array.isArray(circle.memberIds)) return;

    const recipients = circle.memberIds.filter((uid) => uid !== msg.senderId);
    const tokens = [];

    for (const uid of recipients) {
      const userSnap = await admin.firestore().doc(`users/${uid}`).get();
      const userTokens = userSnap.data()?.fcmTokens || [];
      tokens.push(...userTokens);
    }

    if (tokens.length === 0) return;

    await admin.messaging().sendEachForMulticast({
      tokens: [...new Set(tokens)],
      notification: {
        title: `${circle.name || "Study Circle"} • ${msg.senderName || "Member"}`,
        body: msg.text || (msg.imageBase64List?.length || msg.imageBase64 ? "Sent a photo" : "Sent an attachment"),
      },
      android: { priority: "high" },
    });
  }
);

// 2. Direct Chat Message Push
exports.notifyDirectMessage = onDocumentCreated(
  "directChats/{chatId}/messages/{messageId}",
  async (event) => {
    const msg = event.data?.data();
    if (!msg) return;

    const chatSnap = await admin.firestore().doc(`directChats/${event.params.chatId}`).get();
    const members = chatSnap.data()?.members || [];
    const recipientId = members.find((uid) => uid !== msg.senderId);
    if (!recipientId) return;

    const userSnap = await admin.firestore().doc(`users/${recipientId}`).get();
    const tokens = userSnap.data()?.fcmTokens || [];
    if (tokens.length === 0) return;

    await admin.messaging().sendEachForMulticast({
      tokens: [...new Set(tokens)],
      notification: {
        title: msg.senderName || "New Direct Message",
        body: msg.text || (msg.imageBase64List?.length ? "Sent a photo" : "Sent an attachment"),
      },
      android: { priority: "high" },
    });
  }
);