const admin = require("firebase-admin");

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

module.exports = async (req, res) => {
  if (req.method !== "POST") {
    return res.status(405).json({ error: "Method not allowed" });
  }

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : null;
    if (!idToken) return res.status(401).json({ error: "Unauthorized" });

    const decoded = await admin.auth().verifyIdToken(idToken);
    const senderUid = decoded.uid;

    const { type, targetId, title, body } = req.body || {};
    if (!type || !targetId || !title) {
      return res.status(400).json({ error: "Missing fields" });
    }

    let recipientUids = [];

    if (type === "circle") {
      const snap = await admin.firestore().doc(`studyCircles/${targetId}`).get();
      const members = snap.data()?.memberIds || [];
      recipientUids = members.filter((uid) => uid !== senderUid);
    } else if (type === "direct") {
      const snap = await admin.firestore().doc(`directChats/${targetId}`).get();
      const members = snap.data()?.members || [];
      recipientUids = members.filter((uid) => uid !== senderUid);
    }

    const tokens = [];
    for (const uid of recipientUids) {
      const userSnap = await admin.firestore().doc(`users/${uid}`).get();
      const userTokens = userSnap.data()?.fcmTokens || [];
      tokens.push(...userTokens);
    }

    const uniqueTokens = [...new Set(tokens)];
    if (uniqueTokens.length === 0) {
      return res.status(200).json({ sent: 0 });
    }

    const result = await admin.messaging().sendEachForMulticast({
      tokens: uniqueTokens,
      notification: { title, body: body || "New message" },
      android: { priority: "high" },
    });

    return res.status(200).json({ sent: result.successCount });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: err.message });
  }
};