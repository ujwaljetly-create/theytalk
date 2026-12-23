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


test('discussion transcripts and summaries are server-owned and accepted viewers have read access', async () => {
  await env.clearFirestore();
  const alice=env.authenticatedContext('alice').firestore();
  const bob=env.authenticatedContext('bob').firestore();
  const eve=env.authenticatedContext('eve').firestore();
  const session=(db)=>doc(db,'discussions','s1');
  const message=(db)=>doc(db,'discussions','s1','messages','0000');
  const notice=(db)=>doc(db,'discussionNotices','s1_bob');
  await env.withSecurityRulesDisabled(async context=>{
    const d=context.firestore();
    await setDoc(doc(d,'agentGroups','group1'),{ownerId:'alice',name:'Group',agentIds:['a','b']});
    await setDoc(doc(d,'groupInvitations','group1_bob'),{senderId:'alice',receiverId:'bob',groupId:'group1',status:'accepted'});
    await setDoc(session(d),{ownerId:'alice',groupId:'group1',status:'live',title:'A discussion',messageCount:1});
    await setDoc(message(d),{sequence:0,text:'A response',speakerName:'Agent A'});
    await setDoc(notice(d),{userId:'bob',ownerId:'alice',groupId:'group1',discussionId:'s1',title:'A discussion',type:'discussion_started',isRead:false});
    await setDoc(doc(d,'discussionEngine','s1'),{cast:[{objective:'Private objective'}]});
    await setDoc(doc(d,'discussionJobs','s1_0'),{discussionId:'s1',sequence:0});
  });
  await assertSucceeds(getDoc(session(alice)));
  await assertSucceeds(getDoc(session(bob)));
  await assertFails(getDoc(session(eve)));
  await assertSucceeds(getDocs(query(collection(alice,'discussions'),where('ownerId','==','alice'))));
  await assertSucceeds(getDocs(query(collection(bob,'discussions'),where('groupId','==','group1'),where('ownerId','==','alice'))));
  await assertFails(getDocs(collection(bob,'discussions')));
  await assertSucceeds(getDoc(message(bob)));
  await assertSucceeds(getDocs(collection(bob,'discussions','s1','messages')));
  await assertFails(getDoc(message(eve)));
  await assertFails(updateDoc(session(alice),{status:'completed'}));
  await assertFails(updateDoc(session(bob),{summary:'Forged'}));
  await assertFails(setDoc(doc(alice,'discussions','fake'),{ownerId:'alice',status:'live'}));
  await assertFails(updateDoc(message(alice),{text:'Forged'}));
  await assertFails(getDoc(doc(alice,'discussionEngine','s1')));
  await assertFails(setDoc(doc(alice,'discussionJobs','fake'),{discussionId:'s1',sequence:1}));
  await assertSucceeds(getDocs(query(collection(bob,'discussionNotices'),where('userId','==','bob'))));
  await assertFails(getDoc(notice(eve)));
  await assertFails(updateDoc(notice(bob),{title:'Forged'}));
  await assertSucceeds(updateDoc(notice(bob),{isRead:true}));
  await assertFails(setDoc(doc(alice,'discussionNotices','fake'),{userId:'bob',isRead:false}));
  await assertSucceeds(deleteDoc(doc(alice,'groupInvitations','group1_bob')));
  await assertFails(getDoc(session(bob)));
  await assertFails(getDoc(message(bob)));
});
