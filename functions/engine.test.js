'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const e=require('./engine');
const cast=[
  e.normalizeAgent('a',{name:'Nova',characterType:'Scientist',objective:'Private aim'}),
  e.normalizeAgent('b',{name:'Mira',characterType:'Artist',objective:'Private creative aim'}),
];
test('duration and turn budget are bounded, with roughly even pacing',()=>{
  assert.deepEqual(e.plan(1),{durationMs:60000,maxTurns:7,intervalMs:8571});
  assert.deepEqual(e.plan(60),{durationMs:3600000,maxTurns:60,intervalMs:60000});
  assert.throws(()=>e.plan(61)); assert.throws(()=>e.plan(0)); assert.throws(()=>e.plan(1.5));
});
test('public agent metadata cannot contain private traits',()=>{
  assert.deepEqual(e.publicAgent(cast[0]),{id:'a',name:'Nova',role:'Scientist',portrait:0});
  const data=JSON.parse(e.turnInput({topic:'Debate',mode:'Round robin'},cast[0],cast,[],0));
  assert.equal(data.character.objective,'Private aim');
  assert.equal(data.cast[1].objective,undefined);
});
test('provider transport mocks produce distinct sequential turns and moderate output',async()=>{
  const calls=[];
  const fetchImpl=async(url,opts)=>{
    const body=JSON.parse(opts.body);calls.push({url,body});
    return {ok:true,json:async()=>url.endsWith('moderations')?{results:[{flagged:false}]}:
      {status:'completed',output:[{type:'message',content:[{type:'output_text',text:'My perspective is different.'}]}]}};
  };
  const session={title:'Topic',topic:'A safe debate',mode:'Round robin'};
  const first=await e.generateTurn({key:'mock',model:'mock',session,cast,sequence:0,history:[],fetchImpl});
  const second=await e.generateTurn({key:'mock',model:'mock',session,cast,sequence:1,
    history:[{speakerName:'Nova',text:first.text}],fetchImpl});
  assert.equal(first.agent.id,'a');assert.equal(second.agent.id,'b');
  const requests=calls.filter(x=>x.url.endsWith('responses'));
  assert.equal(requests.length,2);
  assert.equal(JSON.parse(requests[1].body.input).recentDiscussion[0].speaker,'Nova');
  assert.equal(requests[0].body.store,false);
  assert.equal(calls.filter(x=>x.url.endsWith('moderations')).length,3);
});
test('flagged or incomplete outputs are not returned',async()=>{
  const flagged=async()=>({ok:true,json:async()=>({results:[{flagged:true}]})});
  await assert.rejects(e.generateTurn({key:'mock',model:'mock',session:{topic:'x'},cast,sequence:0,history:[],fetchImpl:flagged}),{code:'blocked'});
  assert.throws(()=>e.responseText({status:'incomplete'}),{code:'incomplete_response'});
  assert.throws(()=>e.responseText({status:'completed',output:[]}),{code:'empty_response'});
});
test('summary is generated only from supplied transcript',async()=>{
  let summaryInput;
  const fetchImpl=async(url,opts)=>({ok:true,json:async()=>{
    if(url.endsWith('moderations'))return {results:[{flagged:false}]};
    summaryInput=JSON.parse(JSON.parse(opts.body).input);
    return {status:'completed',output:[{type:'message',content:[{type:'output_text',text:'Overview: two perspectives.'}]}]};
  }});
  const text=await e.generateSummary({key:'mock',model:'mock',session:{topic:'Topic'},messages:[{speakerName:'Nova',text:'A point.'}],fetchImpl});
  assert.match(text,/Overview/);assert.equal(summaryInput.transcript[0].text,'A point.');
});
