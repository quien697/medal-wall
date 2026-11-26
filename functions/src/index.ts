import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/https';

initializeApp();

/**
 * Deletes the signed-in caller's account: their user document with everything under it, every
 * file under their Storage folder, then their Firebase account. Each step succeeds when there is
 * nothing left for it to delete, so calling again finishes a deletion that stopped partway.
 */
export const deleteAccount = onCall({ region: 'asia-east1' }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in to delete your account.');
  }

  const firestore = getFirestore();
  await firestore.recursiveDelete(firestore.doc(`users/${uid}`));
  await getStorage().bucket().deleteFiles({ prefix: `users/${uid}/` });

  try {
    await getAuth().deleteUser(uid);
  } catch (error) {
    if ((error as { code?: string }).code !== 'auth/user-not-found') {
      throw error;
    }
  }
});
