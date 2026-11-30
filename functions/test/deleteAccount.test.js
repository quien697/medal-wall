import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

process.env.METADATA_SERVER_DETECTION ??= 'none';
process.env.FIREBASE_CONFIG ??= JSON.stringify({
  projectId: 'demo-medal-wall',
  storageBucket: 'demo-medal-wall.appspot.com',
});

const { deleteAccount } = await import('../lib/index.js');
const { getAuth } = await import('firebase-admin/auth');
const { getFirestore } = await import('firebase-admin/firestore');
const { getStorage } = await import('firebase-admin/storage');

const projectId = 'demo-medal-wall';
const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0]);

function callAs(uid) {
  return deleteAccount.run({
    data: null,
    auth: uid ? { uid, token: { uid, sub: uid }, rawToken: 'token' } : undefined,
    rawRequest: {},
    acceptsStreaming: false,
  });
}

async function seedUser(uid) {
  const firestore = getFirestore();
  await firestore.doc(`users/${uid}`).set({ id: uid, displayName: 'Runner' });
  await firestore.doc(`users/${uid}/medals/medal-1`).set({ id: 'medal-1', name: 'Taipei Marathon' });
  await firestore.doc(`users/${uid}/medals/medal-2`).set({ id: 'medal-2', name: 'Tokyo Marathon' });
  const bucket = getStorage().bucket();
  await bucket.file(`users/${uid}/avatar/avatar.jpg`).save(jpeg, { contentType: 'image/jpeg' });
  await bucket.file(`users/${uid}/medals/medal-1/front.jpg`).save(jpeg, { contentType: 'image/jpeg' });
  await bucket.file(`users/${uid}/medals/medal-1/event/photo-1.jpg`).save(jpeg, { contentType: 'image/jpeg' });
  await getAuth().createUser({ uid });
}

async function documentExists(path) {
  return (await getFirestore().doc(path).get()).exists;
}

async function fileExists(path) {
  const [exists] = await getStorage().bucket().file(path).exists();
  return exists;
}

async function authUserExists(uid) {
  try {
    await getAuth().getUser(uid);
    return true;
  } catch (error) {
    if (error.code === 'auth/user-not-found') return false;
    throw error;
  }
}

afterEach(async () => {
  await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${projectId}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${projectId}/accounts`, {
    method: 'DELETE',
  });
  await getStorage().bucket().deleteFiles();
});

test('a call without a signed-in user is refused and deletes nothing', async () => {
  await seedUser('abc');

  await assert.rejects(callAs(undefined), { code: 'unauthenticated' });

  assert.equal(await documentExists('users/abc'), true);
  assert.equal(await documentExists('users/abc/medals/medal-1'), true);
  assert.equal(await fileExists('users/abc/avatar/avatar.jpg'), true);
  assert.equal(await authUserExists('abc'), true);
});

test("a call deletes the caller's document, medals, files and Firebase account", async () => {
  await seedUser('abc');

  await callAs('abc');

  assert.equal(await documentExists('users/abc'), false);
  assert.equal(await documentExists('users/abc/medals/medal-1'), false);
  assert.equal(await documentExists('users/abc/medals/medal-2'), false);
  assert.equal(await fileExists('users/abc/avatar/avatar.jpg'), false);
  assert.equal(await fileExists('users/abc/medals/medal-1/front.jpg'), false);
  assert.equal(await fileExists('users/abc/medals/medal-1/event/photo-1.jpg'), false);
  assert.equal(await authUserExists('abc'), false);
});

test('a call marks the account deleted, so the rules refuse what a device still signed in adds', async () => {
  await seedUser('abc');

  await callAs('abc');

  assert.equal(await documentExists('deletedAccounts/abc'), true);
});

test("another user's data stays, including a uid that starts with the caller's", async () => {
  await seedUser('abc');
  await seedUser('abcd');

  await callAs('abc');

  assert.equal(await documentExists('users/abcd'), true);
  assert.equal(await documentExists('users/abcd/medals/medal-1'), true);
  assert.equal(await fileExists('users/abcd/avatar/avatar.jpg'), true);
  assert.equal(await fileExists('users/abcd/medals/medal-1/event/photo-1.jpg'), true);
  assert.equal(await authUserExists('abcd'), true);
  assert.equal(await documentExists('deletedAccounts/abcd'), false);
});

test('a race the caller created stays', async () => {
  await seedUser('abc');
  await getFirestore().doc('races/race-1').set({ id: 'race-1', name: 'Taipei Marathon', createdBy: 'abc' });
  await getFirestore().doc('races/race-1/editions/edition-1').set({ id: 'edition-1', createdBy: 'abc' });

  await callAs('abc');

  assert.equal((await getFirestore().doc('races/race-1').get()).get('createdBy'), 'abc');
  assert.equal(await documentExists('races/race-1/editions/edition-1'), true);
});

test('a call after the data is gone deletes the Firebase account and succeeds', async () => {
  await getAuth().createUser({ uid: 'abc' });

  await callAs('abc');

  assert.equal(await authUserExists('abc'), false);
});

test('a call after the Firebase account is gone deletes the data and succeeds', async () => {
  await seedUser('abc');
  await getAuth().deleteUser('abc');

  await callAs('abc');

  assert.equal(await documentExists('users/abc'), false);
  assert.equal(await fileExists('users/abc/avatar/avatar.jpg'), false);
});
