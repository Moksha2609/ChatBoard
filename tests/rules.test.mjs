import {
  initializeTestEnvironment, assertSucceeds, assertFails,
} from '@firebase/rules-unit-testing';
import {
  doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc,
  serverTimestamp, collection, onSnapshot, runTransaction,
} from 'firebase/firestore';
import { before, after, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const projectId = 'demo-chatboard';
let env;
let ada;
let grace;
let guest;

const profile = (uid) => ({
  uid, firstName: uid, lastName: 'Test', role: 'member',
  registrationDateTime: serverTimestamp(),
});
const message = (uid = 'ada') => ({
  text: 'Hello from the board',
  authorUid: uid,
  authorName: uid + ' Test',
  createdAt: serverTimestamp(),
  editedAt: null,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  ada = env.authenticatedContext('ada').firestore();
  grace = env.authenticatedContext('grace').firestore();
  guest = env.unauthenticatedContext().firestore();
});
beforeEach(async () => {
  await env.clearFirestore();
});
after(async () => {
  await env?.cleanup();
});

async function seedProfiles() {
  await assertSucceeds(setDoc(doc(ada, 'users/ada'), profile('ada')));
  await assertSucceeds(setDoc(doc(grace, 'users/grace'), profile('grace')));
}

async function createAdaMessage(id = 'm1') {
  await seedProfiles();
  await assertSucceeds(setDoc(doc(ada, 'messages/' + id), message()));
}

test('an owner creates a profile with exactly five required fields', async () => {
  await assertSucceeds(setDoc(doc(ada, 'users/ada'), profile('ada')));
  const data = (await assertSucceeds(getDoc(doc(ada, 'users/ada')))).data();
  assert.deepEqual(Object.keys(data).sort(), [
    'firstName', 'lastName', 'registrationDateTime', 'role', 'uid',
  ]);
  assert.equal(data.uid, 'ada');
  assert.equal(data.role, 'member');
  assert.ok(data.registrationDateTime);
});

test('profiles are private: signed-out, cross-user and list are denied', async () => {
  await seedProfiles();
  await assertFails(getDoc(doc(grace, 'users/ada')));
  await assertFails(getDoc(doc(guest, 'users/ada')));
  await assertFails(getDocs(collection(ada, 'users')));
});

test('profiles cannot be changed, deleted, forged or elevated to admin', async () => {
  await seedProfiles();
  await assertFails(updateDoc(doc(ada, 'users/ada'), { role: 'admin' }));
  await assertFails(deleteDoc(doc(ada, 'users/ada')));
  await assertFails(setDoc(doc(ada, 'users/forged'), profile('forged')));
  await assertFails(setDoc(doc(ada, 'users/admin'), {
    ...profile('admin'), role: 'admin',
  }));
  await assertFails(setDoc(doc(guest, 'users/guest'), profile('guest')));
});

test('only an authenticated user can read messages', async () => {
  await createAdaMessage();
  await assertSucceeds(getDoc(doc(grace, 'messages/m1')));
  await assertSucceeds(getDocs(collection(grace, 'messages')));
  await assertFails(getDoc(doc(guest, 'messages/m1')));
  await assertFails(getDocs(collection(guest, 'messages')));
});

test('a valid author can create, edit and delete a message', async () => {
  await createAdaMessage();
  await assertSucceeds(updateDoc(doc(ada, 'messages/m1'), {
    text: 'Edited by Ada', editedAt: serverTimestamp(),
  }));
  const updated = (await getDoc(doc(ada, 'messages/m1'))).data();
  assert.equal(updated.text, 'Edited by Ada');
  assert.ok(updated.editedAt);
  await assertSucceeds(deleteDoc(doc(ada, 'messages/m1')));
  assert.equal((await getDoc(doc(grace, 'messages/m1'))).exists(), false);
});

test('wrong-uid and anonymous clients cannot update or delete a post', async () => {
  await createAdaMessage();
  await assertFails(updateDoc(doc(grace, 'messages/m1'), {
    text: 'Hijacked', editedAt: serverTimestamp(),
  }));
  await assertFails(deleteDoc(doc(grace, 'messages/m1')));
  await assertFails(updateDoc(doc(guest, 'messages/m1'), {
    text: 'Anonymous edit', editedAt: serverTimestamp(),
  }));
  await assertFails(deleteDoc(doc(guest, 'messages/m1')));
});

test('forged UID, forged name, anonymous create and extra fields are denied', async () => {
  await seedProfiles();
  await assertFails(setDoc(doc(grace, 'messages/forged'), message('ada')));
  await assertFails(setDoc(doc(grace, 'messages/wrongName'), {
    ...message('grace'), authorName: 'ada Test',
  }));
  await assertFails(setDoc(doc(guest, 'messages/anon'), message()));
  await assertFails(setDoc(doc(ada, 'messages/extra'), {
    ...message(), role: 'admin',
  }));
});

test('owner cannot reassign ownership or modify creation time', async () => {
  await createAdaMessage();
  await assertFails(updateDoc(doc(ada, 'messages/m1'), {
    authorUid: 'grace',
  }));
  await assertFails(updateDoc(doc(ada, 'messages/m1'), {
    authorName: 'Grace Test',
  }));
  await assertFails(updateDoc(doc(ada, 'messages/m1'), {
    createdAt: serverTimestamp(),
  }));
});

test('invalid text or client clock is denied by server rules', async () => {
  await seedProfiles();
  await assertFails(setDoc(doc(ada, 'messages/blank'), {
    ...message(), text: '   ',
  }));
  await assertFails(setDoc(doc(ada, 'messages/long'), {
    ...message(), text: 'a'.repeat(1001),
  }));
  await assertFails(setDoc(doc(ada, 'messages/localClock'), {
    ...message(), createdAt: new Date('2020-01-01'),
  }));
  await assertSucceeds(setDoc(doc(ada, 'messages/valid'), message()));
  await assertFails(updateDoc(doc(ada, 'messages/valid'), {
    text: '   ', editedAt: serverTimestamp(),
  }));
});

test('a stable request ID produces one document even under concurrent retry', async () => {
  await seedProfiles();
  const reference = doc(ada, 'messages/retry-001');
  const createOnce = () => runTransaction(ada, async (tx) => {
    if (!(await tx.get(reference)).exists()) tx.set(reference, message());
  });
  await Promise.all([createOnce(), createOnce()]);
  const records = await getDocs(collection(ada, 'messages'));
  assert.equal(records.size, 1);
  assert.equal(records.docs[0].id, 'retry-001');
  assert.equal(records.docs[0].data().text, 'Hello from the board');
});

test('a different signed-in user observes a live update without polling', async () => {
  await seedProfiles();
  const reference = doc(grace, 'messages/live');
  let unsubscribe;
  let timer;
  const observed = new Promise((resolve, reject) => {
    timer = setTimeout(() => reject(new Error('Timed out awaiting live snapshot')), 10000);
    unsubscribe = onSnapshot(reference, (snapshot) => {
      if (snapshot.exists()) resolve(snapshot.data().text);
    }, reject);
  });
  try {
    await assertSucceeds(setDoc(doc(ada, 'messages/live'), message()));
    assert.equal(await observed, 'Hello from the board');
  } finally {
    clearTimeout(timer);
    unsubscribe?.();
  }
});

test('unknown paths are denied by default', async () => {
  await assertFails(setDoc(doc(ada, 'admin/settings'), { open: true }));
  await assertFails(getDoc(doc(ada, 'admin/settings')));
});
