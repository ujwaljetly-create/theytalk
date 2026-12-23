'use strict';
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { defineSecret, defineString } = require('firebase-functions/params');
const { logger } = require('firebase-functions');
const { randomUUID } = require('node:crypto');
const { setTimeout: sleep } = require('node:timers/promises');
const E = require('./engine');

initializeApp();
const db = getFirestore();
const REGION = 'us-central1';
const OPENAI_KEY = defineSecret('OPENAI_API_KEY');
const OPENAI_MODEL = defineString('THEYTALK_OPENAI_MODEL', {default:E.DEFAULT_MODEL});
const callOptions = {region:REGION, timeoutSeconds:30, maxInstances:5};
const sessions = db.collection('discussions');
const engines = db.collection('discussionEngine');
const jobs = db.collection('discussionJobs');
const locks = db.collection('discussionLocks');
const notices = db.collection('discussionNotices');
const active = s => s && (s.status === 'queued' || s.status === 'live');
const nowStamp = () => Timestamp.now();
const stamp = ms => Timestamp.fromMillis(ms);
const ms = ts => ts && typeof ts.toMillis === 'function' ? ts.toMillis() : 0;
const dateKey = () => new Date().toISOString().slice(0,10);
const jobId = (id,seq) => id + '_' + seq;

function requireAuth(request, verified = false) {
  if (!request.auth) throw new HttpsError('unauthenticated','Sign in first.');
  if (verified && request.auth.token.email_verified !== true) {
    throw new HttpsError('failed-precondition','Verify your email before starting a paid AI discussion.');
  }
  return request.auth.uid;
}
function requireId(id) {
  if (!E.validId(id)) throw new HttpsError('invalid-argument','Invalid identifier.');
  return id;
}
function fail(message) { throw new HttpsError('failed-precondition',message); }
function makeJob(tx, discussionId, sequence, plannedAt) {
  tx.create(jobs.doc(jobId(discussionId,sequence)), {
    discussionId, sequence, plannedAt, state:'queued', attempts:0, createdAt:nowStamp(),
  });
}

// Every terminal transition releases only the matching owner's lock.
// Must be called before any writes in this transaction, because it reads the lock.
async function finishInTx(tx, ref, session, status, reason) {
  const lockRef = locks.doc(session.ownerId);
  const lock = await tx.get(lockRef);
  tx.update(ref, {status, finishReason:reason, finishedAt:nowStamp(), currentSpeakerId:''});
  if (lock.exists && lock.data().discussionId === ref.id) tx.delete(lockRef);
  tx.delete(engines.doc(ref.id));
}

exports.startDiscussion = onCall(callOptions, async request => {
  const uid = requireAuth(request,true);
  const draftId = requireId(request.data?.draftId);
  const discussionId = requireId(request.data?.requestId);
  const ref = sessions.doc(discussionId);
  const lockRef = locks.doc(uid);
  const today = dateKey();
  const userUsageRef = db.collection('discussionUsage').doc(uid + '_' + today);
  const globalUsageRef = db.collection('discussionDaily').doc(today);
  return db.runTransaction(async tx => {
    const [existing, draftSnap, lockSnap, usageSnap, globalSnap] = await tx.getAll(
      ref, db.collection('sceneDrafts').doc(draftId), lockRef,userUsageRef,globalUsageRef);
    if (existing.exists) {
      const prior=existing.data();
      if (prior.ownerId !== uid || prior.draftId !== draftId) {
        throw new HttpsError('permission-denied','Discussion ID unavailable.');
      }
      return {discussionId:ref.id};
    }
    if (!draftSnap.exists || draftSnap.data().ownerId !== uid) {
      throw new HttpsError('permission-denied','You can only start your own saved scene.');
    }
    const draft=draftSnap.data();
    const currentTime=Date.now();
    let staleRef=null, staleSession=null;
    if (lockSnap.exists && E.validId(lockSnap.data().discussionId)) {
      const priorRef=sessions.doc(lockSnap.data().discussionId);
      const prior=await tx.get(priorRef);
      if (prior.exists && active(prior.data())) {
        const data=prior.data();
        const deadline=data.status==='live' ? ms(data.endsAt) : ms(data.createdAt)+180000;
        if (deadline > currentTime) {
          if (data.draftId===draftId) return {discussionId:prior.id};
          fail('You already have an active discussion. Open it from the Library and stop it first.');
        }
        staleRef=priorRef; staleSession=data;
      }
    }
    if (draft.status!=='draft' || !Array.isArray(draft.agentIds) ||
      draft.agentIds.length<2 || draft.agentIds.length>8 ||
      draft.agentIds.some(id=>!E.validId(id)) ||
      new Set(draft.agentIds).size!==draft.agentIds.length || !E.MODES.has(draft.mode)) {
      fail('Edit your scene and select 2–8 available agents.');
    }
    const title=E.clean(draft.title,100), topic=E.clean(draft.topic,500);
    if (!title || !topic) fail('The saved scene needs a title and topic.');
    let config;
    try { config=E.plan(draft.durationMinutes); } catch (_) { fail('Choose a duration of 1–60 minutes.'); }
    const count=usageSnap.data()?.starts||0;
    const globalCount=globalSnap.data()?.starts||0;
    const reserved=globalSnap.data()?.reservedTurns||0;
    if (count>=5) throw new HttpsError('resource-exhausted','You have reached the beta limit of 5 new discussions per UTC day.');
    if (globalCount>=20 || reserved+config.maxTurns>600) {
      throw new HttpsError('resource-exhausted','The daily beta AI capacity has been reached. Try again tomorrow (UTC).');
    }
    const agentRefs=draft.agentIds.map(id=>db.collection('agents').doc(id));
    const agentSnaps=await tx.getAll(...agentRefs);
    const cast=[];
    for (const agent of agentSnaps) {
      if (!agent.exists || agent.data().ownerId!==uid) fail('One of the saved agents was deleted or is unavailable. Edit the scene first.');
      try {cast.push(E.normalizeAgent(agent.id,agent.data()));} catch (_) {fail('One of your agents is missing its name or role. Edit it first.');}
    }
    let groupId='', invited=[];
    if (draft.groupId) {
      groupId=requireId(draft.groupId);
      const groupSnap=await tx.get(db.collection('agentGroups').doc(groupId));
      if (!groupSnap.exists || groupSnap.data().ownerId!==uid) fail('The selected group is no longer available.');
      const groupIds=groupSnap.data().agentIds;
      if (!Array.isArray(groupIds) || groupIds.length!==draft.agentIds.length ||
          !draft.agentIds.every(id=>groupIds.includes(id))) {
        fail('The saved group cast has changed. Edit your scene before starting.');
      }
      const groupInvites=await tx.get(db.collection('groupInvitations')
        .where('senderId','==',uid).where('groupId','==',groupId).where('status','==','accepted').limit(100));
      invited=groupInvites.docs.map(d=>d.data().receiverId).filter(id=>E.validId(id)&&id!==uid);
    }
    // All reads complete. Atomically write the public session, private configuration,
    // per-user lock, budget reservations, first work item and viewer notifications.
    const created=nowStamp();
    if (staleRef && staleSession) {
      tx.update(staleRef,{status:staleSession.status==='queued'?'failed':'completed',finishReason:staleSession.status==='queued'?'The discussion worker did not start in time.':'duration_elapsed',finishedAt:created,currentSpeakerId:''});
      tx.delete(engines.doc(staleRef.id));
    }
    tx.create(ref,{
      ownerId:uid,draftId,title,topic,groupId,mode:draft.mode,durationMinutes:draft.durationMinutes,
      agents:cast.map(E.publicAgent),status:'queued',createdAt:created,startedAt:null,
      endsAt:null,finishedAt:null,finishReason:'',messageCount:0,currentSpeakerId:'',
      maxTurns:config.maxTurns,intervalMs:config.intervalMs,summaryStatus:'not_requested',summaryAttempts:0,
    });
    tx.create(engines.doc(ref.id),{cast,createdAt:created});
    tx.set(lockRef,{discussionId:ref.id,expiresAt:stamp(currentTime+config.durationMs+180000)});
    tx.set(userUsageRef,{starts:count+1,updatedAt:created},{merge:true});
    tx.set(globalUsageRef,{starts:globalCount+1,reservedTurns:reserved+config.maxTurns,updatedAt:created},{merge:true});
    makeJob(tx,ref.id,0,created);
    for(const viewer of new Set(invited)) {
      tx.create(notices.doc(ref.id+'_'+viewer),{
        userId:viewer,ownerId:uid,groupId,discussionId:ref.id,title,
        type:'discussion_started',isRead:false,createdAt:created,
      });
    }
    return {discussionId:ref.id};
  });
});

exports.stopDiscussion = onCall(callOptions, async request => {
  const uid=requireAuth(request);
  const ref=sessions.doc(requireId(request.data?.discussionId));
  return db.runTransaction(async tx=>{
    const snap=await tx.get(ref);
    if(!snap.exists || snap.data().ownerId!==uid) throw new HttpsError('permission-denied','Only the host can stop this discussion.');
    const s=snap.data();
    if(active(s)) await finishInTx(tx,ref,s,'stopped','host_stopped');
    return {ok:true};
  });
});

// Firestore may deliver the same event more than once. A transactional lease and
// deterministic message/job IDs make transcript commits idempotent. At most two
// attempts can claim a job; an API error ends the discussion rather than looping.
exports.runDiscussionTurn=onDocumentCreated({
  document:'discussionJobs/{jobId}',retry:true,secrets:[OPENAI_KEY],
  timeoutSeconds:180,maxInstances:10,concurrency:4,memory:'256MiB',
},async event=>{
  const raw=event.data?.data();
  if(!raw || !E.validId(raw.discussionId) || !Number.isInteger(raw.sequence) ||
      raw.sequence<0 || raw.sequence>E.MAX_TURNS) return;
  const ref=sessions.doc(raw.discussionId), jobRef=jobs.doc(event.params.jobId);
  if(jobRef.id!==jobId(ref.id,raw.sequence)) return;
  const waiting=Math.min(70000,Math.max(0,ms(raw.plannedAt)-Date.now()));
  if(waiting>0) await sleep(waiting);
  const leaseToken=randomUUID();
  const claim=await db.runTransaction(async tx=>{
    const [jSnap,sSnap,engineSnap]=await tx.getAll(jobRef,ref,engines.doc(ref.id));
    if(!jSnap.exists || jSnap.data().state==='done') return null;
    const job=jSnap.data(), s=sSnap.data(), now=Date.now();
    if(!sSnap.exists || !active(s)){
      tx.update(jobRef,{state:'done'});return null;
    }
    if(s.status==='live' && now>=ms(s.endsAt)){
      await finishInTx(tx,ref,s,'completed','duration_elapsed');tx.update(jobRef,{state:'done'});return null;
    }
    if(s.status==='queued' && now-ms(s.createdAt)>180000){
      await finishInTx(tx,ref,s,'failed','The discussion worker did not start in time.');
      tx.update(jobRef,{state:'done'});return null;
    }
    if(raw.sequence>=s.maxTurns){
      // Finalizer receives no model call. It is normally scheduled exactly at the deadline.
      await finishInTx(tx,ref,s,'completed','turn_limit');tx.update(jobRef,{state:'done'});return null;
    }
    if(job.state==='running' && ms(job.leaseUntil)>now) return {leased:true};
    if((job.attempts||0)>=2 || !engineSnap.exists || raw.sequence!==s.messageCount){
      await finishInTx(tx,ref,s,'failed','The conversation worker could not recover. Start a new discussion.');
      tx.update(jobRef,{state:'done'});return null;
    }
    const cast=engineSnap.data().cast;
    if(!Array.isArray(cast)||cast.length<2){
      await finishInTx(tx,ref,s,'failed','The agent configuration is unavailable.');
      tx.update(jobRef,{state:'done'});return null;
    }
    const patch={status:'live',currentSpeakerId:cast[raw.sequence%cast.length].id};
    if(s.status==='queued'){
      patch.startedAt=stamp(now);
      patch.endsAt=stamp(now+s.durationMinutes*60000);
    }
    tx.update(ref,patch);
    tx.update(jobRef,{state:'running',leaseToken,leaseUntil:stamp(now+110000),attempts:(job.attempts||0)+1});
    return {session:{...s,...patch},cast};
  });
  if(!claim)return;
  if(claim.leased)throw new Error('Turn is leased; retry after the running invocation finishes.');
  // Re-read current session after claim, so a stop that happened during scheduling
  // does not initiate another paid request. A request already in flight may finish.
  const latest=(await ref.get()).data();
  if(!active(latest)) { await jobRef.update({state:'done'});return; }
  let reply;
  try {
    const recent=await ref.collection('messages').orderBy('sequence','desc').limit(16).get();
    const history=recent.docs.map(d=>d.data()).reverse();
    reply=await E.generateTurn({key:OPENAI_KEY.value(),model:OPENAI_MODEL.value(),session:claim.session,
      cast:claim.cast,sequence:raw.sequence,history});
  } catch(error) {
    logger.warn('Discussion AI turn failed',{discussionId:ref.id,sequence:raw.sequence,code:error.code||'transport_error'});
    await db.runTransaction(async tx=>{
      const [current,job]=await tx.getAll(ref,jobRef);
      if(!job.exists||job.data().leaseToken!==leaseToken||job.data().state!=='running')return;
      if(current.exists && active(current.data())) {
        await finishInTx(tx,ref,current.data(),'failed',E.publicError(error));
      }
      tx.update(jobRef,{state:'done'});
    });return;
  }
  await db.runTransaction(async tx=>{
    const [current,job]=await tx.getAll(ref,jobRef);
    if(!job.exists || job.data().leaseToken!==leaseToken || job.data().state!=='running')return;
    const s=current.data();
    if(!current.exists||!active(s)){tx.update(jobRef,{state:'done'});return;}
    const now=Date.now();
    if(now>=ms(s.endsAt)){
      await finishInTx(tx,ref,s,'completed','duration_elapsed');tx.update(jobRef,{state:'done'});return;
    }
    const sequence=raw.sequence;
    // A committed message and successor job are created together, exactly once.
    tx.create(ref.collection('messages').doc(String(sequence).padStart(4,'0')),{
      sequence,agentId:reply.agent.id,speakerName:reply.agent.name,speakerRole:reply.agent.role,
      portrait:reply.agent.portrait,text:reply.text,createdAt:stamp(now),
    });
    const next=sequence+1;
    tx.update(ref,{messageCount:next,currentSpeakerId:''});
    const nominal=next>=s.maxTurns?ms(s.endsAt):ms(s.startedAt)+next*s.intervalMs;
    const plannedAt=stamp(Math.min(ms(s.endsAt),Math.max(now+1500,nominal)));
    makeJob(tx,ref.id,next,plannedAt);
    tx.update(jobRef,{state:'done'});
  });
});

async function canReadSession(tx,session,uid) {
  if(session.ownerId===uid)return true;
  if(!E.validId(session.groupId))return false;
  const [group,invite]=await tx.getAll(db.collection('agentGroups').doc(session.groupId),
    db.collection('groupInvitations').doc(session.groupId+'_'+uid));
  return group.exists&&group.data().ownerId===session.ownerId&&invite.exists&&
    invite.data().senderId===session.ownerId&&invite.data().receiverId===uid&&
    invite.data().groupId===session.groupId&&invite.data().status==='accepted';
}
exports.summarizeDiscussion=onCall({region:REGION,timeoutSeconds:90,maxInstances:5,secrets:[OPENAI_KEY]},async request=>{
  const uid=requireAuth(request);
  const ref=sessions.doc(requireId(request.data?.discussionId));
  const token=randomUUID();
  const claim=await db.runTransaction(async tx=>{
    const snap=await tx.get(ref);
    if(!snap.exists||!await canReadSession(tx,snap.data(),uid))throw new HttpsError('permission-denied','You cannot view this discussion.');
    const s=snap.data();
    if(!E.TERMINAL.has(s.status)||!s.messageCount)fail('A summary is available after the discussion ends with at least one message.');
    if(s.summaryStatus==='ready')return {ready:true};
    if(s.summaryStatus==='generating'&&ms(s.summaryLeaseUntil)>Date.now())return {generating:true};
    if((s.summaryAttempts||0)>=2)fail('The beta summary retry limit has been reached.');
    tx.update(ref,{summaryStatus:'generating',summaryLeaseToken:token,summaryLeaseUntil:stamp(Date.now()+100000),summaryAttempts:(s.summaryAttempts||0)+1});
    return {session:s};
  });
  if(claim.ready||claim.generating)return {status:claim.ready?'ready':'generating'};
  try {
    const snap=await ref.collection('messages').orderBy('sequence').limit(E.MAX_TURNS).get();
    if(snap.empty)fail('No messages are available.');
    const text=await E.generateSummary({key:OPENAI_KEY.value(),model:OPENAI_MODEL.value(),session:claim.session,messages:snap.docs.map(d=>d.data())});
    await db.runTransaction(async tx=>{
      const current=await tx.get(ref);
      if(current.exists&&current.data().summaryLeaseToken===token)
        tx.update(ref,{summaryStatus:'ready',summary:text,summaryCreatedAt:nowStamp(),
          summaryLeaseToken:FieldValue.delete(),summaryLeaseUntil:FieldValue.delete(),summaryError:FieldValue.delete()});
    });
    return {status:'ready'};
  } catch(error) {
    logger.warn('Summary generation failed',{discussionId:ref.id,code:error.code||'transport_error'});
    await db.runTransaction(async tx=>{
      const current=await tx.get(ref);
      if(current.exists&&current.data().summaryLeaseToken===token)
        tx.update(ref,{summaryStatus:'failed',summaryError:E.publicError(error),
          summaryLeaseToken:FieldValue.delete(),summaryLeaseUntil:FieldValue.delete()});
    });
    throw new HttpsError('unavailable','The summary could not be generated. Check the discussion status.');
  }
});
