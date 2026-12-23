import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where } from 'firebase/firestore';

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-theytalk',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => { await env?.cleanup(); });

test('friend and group invitation authorization, privacy and revocation', async () => {
  await env.clearFirestore();
  const db = (uid) => env.authenticatedContext(uid, { email: uid + '@example.test' }).firestore();
  const alice = db('alice'), bob = db('bob'), eve = db('eve');
  const anon = env.unauthenticatedContext().firestore();
  const publicProfile = (db, id) => doc(db, 'publicProfiles', id);
  const request = (db, id = 'alice_bob') => doc(db, 'friendRequests', id);
  const group = (db) => doc(db, 'agentGroups', 'group1');
  const invite = (db, id = 'group1_bob') => doc(db, 'groupInvitations', id);
  const reply = (status) => ({ status, respondedAt: serverTimestamp() });

  await assertSucceeds(setDoc(publicProfile(alice,'alice'), { displayName: 'Alice' }));
  await assertSucceeds(setDoc(publicProfile(bob,'bob'), { displayName: 'Bob' }));
  await assertSucceeds(setDoc(publicProfile(eve,'eve'), { displayName: 'Eve' }));
  await assertFails(getDoc(publicProfile(anon,'alice')));
  await assertFails(getDocs(collection(bob,'publicProfiles')));
  await assertFails(setDoc(publicProfile(alice,'alice'), { displayName: 'Alice', email: 'private@example.test' }));
  await assertFails(setDoc(publicProfile(eve,'alice'), { displayName: 'Impersonator' }));
  await assertSucceeds(getDoc(publicProfile(bob,'alice')));
  await assertSucceeds(setDoc(doc(alice,'users','alice'), {
    displayName: 'Alice', email: 'alice@example.test', emailLower: 'alice@example.test', createdAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(bob,'users','alice')));
  await assertSucceeds(setDoc(doc(alice,'agents','agent1'), {
    ownerId: 'alice', name: 'Nova', characterType:'Scientist', personality:'Curious', expertise:'Physics',
    objective:'Private objective', createdAt:serverTimestamp(),
  }));
  await assertSucceeds(setDoc(group(alice), {
    ownerId:'alice', name:'Studio', agentIds:['agent1','agent2'], agentNames:['Nova','Mira'],
    createdAt:serverTimestamp(),
  }));

  const friendData = { senderId:'alice', receiverId:'bob', senderName:'Alice', receiverName:'Bob',
    status:'pending', createdAt:serverTimestamp() };
  await assertFails(setDoc(request(alice), {...friendData, status:'accepted'}));
  await assertFails(setDoc(request(eve), friendData));
  await assertSucceeds(setDoc(request(alice), friendData));
  await assertFails(setDoc(request(bob,'bob_alice'), {
    senderId:'bob', receiverId:'alice', senderName:'Bob', receiverName:'Alice', status:'pending', createdAt:serverTimestamp(),
  }));
  await assertSucceeds(getDocs(query(collection(bob,'friendRequests'), where('receiverId','==','bob'))));
  await assertFails(getDocs(collection(bob,'friendRequests')));
  await assertFails(getDoc(request(eve)));
  await assertFails(updateDoc(request(alice), reply('accepted')));
  await assertFails(updateDoc(request(bob), {...reply('accepted'), senderId:'eve'}));

  const inviteData = { groupId:'group1', groupName:'Studio', senderId:'alice', receiverId:'bob',
    senderName:'Alice', receiverName:'Bob', friendRequestId:'alice_bob', status:'pending', createdAt:serverTimestamp() };
  await assertFails(setDoc(invite(alice), inviteData));
  await assertSucceeds(updateDoc(request(bob), reply('accepted')));
  await assertFails(updateDoc(request(bob), reply('declined')));
  await assertFails(setDoc(invite(eve), inviteData));
  await assertFails(setDoc(invite(alice), {...inviteData, status:'accepted'}));
  await assertFails(setDoc(invite(alice,'group1_eve'), {...inviteData, receiverId:'eve', receiverName:'Eve'}));
  await assertSucceeds(setDoc(invite(alice), inviteData));
  await assertSucceeds(getDocs(query(collection(bob,'groupInvitations'), where('receiverId','==','bob'))));
  await assertFails(getDoc(group(bob)));
  await assertFails(getDoc(invite(eve)));
  await assertFails(updateDoc(invite(alice), reply('accepted')));
  await assertSucceeds(updateDoc(invite(bob), reply('accepted')));
  await assertSucceeds(getDoc(group(bob)));
  await assertFails(getDocs(collection(bob,'agentGroups')));
  await assertFails(getDoc(group(eve)));
  await assertFails(getDoc(doc(bob,'agents','agent1')));
  await assertFails(updateDoc(group(bob), {name:'Tampered'}));
  await assertFails(deleteDoc(invite(eve)));
  await assertSucceeds(deleteDoc(invite(alice)));
  await assertFails(getDoc(group(bob)));
  await assertSucceeds(setDoc(invite(alice), inviteData));
  await assertSucceeds(updateDoc(invite(bob), reply('declined')));
  await assertFails(getDoc(group(bob)));
  await assertSucceeds(deleteDoc(invite(alice)));
  await assertSucceeds(setDoc(invite(alice), inviteData));
  await assertSucceeds(deleteDoc(request(bob)));
  await assertFails(updateDoc(invite(bob), reply('accepted')));
});


test('scene drafts are private and cannot be marked live by a client', async () => {
  await env.clearFirestore();
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  const draft = (db, id = 'one') => doc(db, 'sceneDrafts', id);
  const payload = {
    ownerId: 'alice', title: 'Future of work', topic: 'How will AI change jobs?',
    groupId: '', agentIds: ['agent1','agent2'], agentNames: ['Nova','Mira'],
    agentRoles: ['Scientist','Economist'], portraits: [0,1],
    durationMinutes: 30, mode: 'Structured debate', status: 'draft',
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
  };
  await assertFails(setDoc(draft(bob), payload));
  await assertFails(setDoc(draft(alice,'invalid'), {...payload, durationMinutes: 61}));
  await assertFails(setDoc(draft(alice,'duplicate'), {...payload, agentIds:['agent1','agent1']}));
  await assertFails(setDoc(draft(alice,'live'), {...payload, status:'live'}));
  await assertSucceeds(setDoc(draft(alice), payload));
  await assertSucceeds(getDoc(draft(alice)));
  await assertFails(getDoc(draft(bob)));
  await assertFails(getDocs(collection(alice,'sceneDrafts')));
  await assertSucceeds(getDocs(query(collection(alice,'sceneDrafts'),where('ownerId','==','alice'))));
  await assertFails(updateDoc(draft(bob), { title: 'Tampered', updatedAt:serverTimestamp() }));
  await assertFails(updateDoc(draft(alice), { status: 'live', updatedAt:serverTimestamp() }));
  await assertFails(updateDoc(draft(alice), { ownerId: 'bob', updatedAt:serverTimestamp() }));
  await assertSucceeds(updateDoc(draft(alice), { title: 'New title', updatedAt:serverTimestamp() }));
  await assertFails(deleteDoc(draft(bob)));
  await assertSucceeds(deleteDoc(draft(alice)));
});
