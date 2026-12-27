'use strict';
const $=s=>document.querySelector(s),page=$('#page'),nav=$('#nav'),sheet=$('#sheet'),shade=$('#shade');
const pad=n=>('0'+n).slice(-2),local=d=>d.getFullYear()+'-'+pad(d.getMonth()+1)+'-'+pad(d.getDate());
const today=()=>local(new Date()),current=()=>today().slice(0,7),date=s=>new Date(s+'T12:00:00');
const format=(d,opts)=>d.toLocaleDateString('en-US',opts),monthName=m=>format(date(m+'-01'),{month:'long',year:'numeric'});
const pretty=s=>format(date(s),{month:'short',day:'numeric'});
const esc=v=>String(v).replace(/[&<>"']/g,x=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[x]));
const money=n=>'₱'+(n/100).toLocaleString('en-US',{minimumFractionDigits:n%100?2:0,maximumFractionDigits:2});
function readMoney(s){
    s=s.trim();
    if(!/^(?:\d{1,9}|\d{1,3}(?:,\d{3}){1,2})(?:\.\d{1,2})?$/.test(s))return 0;
    const p=s.replace(/,/g,'').split('.');
    return Number(p[0])*100+Number(((p[1]||'')+'00').slice(0,2));
}
const defaults=['Groceries','Bills','Dining','Transport','Shopping','Home','Health','Other'];
const glyphs=['cart','bolt','food','car','bag','home','heart','more','tag'];
const colors=['#078660','#c17209','#dc5862','#3970d1','#994cdc','#008497','#c83981','#64718a','#5b50d0'];
function fresh(){return {version:1,cats:defaults.map((name,i)=>({id:'c'+i,name,style:i,plans:{},rem:null})),wallets:['Cash','GCash','Maya','Bank','Card'],items:[]}}
const device=window.Piso||{load:()=>localStorage.piso,save:raw=>{localStorage.piso=raw;return true},notifications:()=>true,enable:()=>{},file:()=>toast('Open on Android to use backups.')};
let raw=device.load(),db=raw?JSON.parse(raw):fresh(),month=current(),lastMonth=month,tab=location.hash==='#budgets'?'budgets':'home',filter='',wallet='',query='',limit=60;
let timer,restore=null,prevFocus;
function toast(msg){
    const t=$('#toast');t.textContent=msg;t.hidden=false;
    clearTimeout(timer);timer=setTimeout(()=>t.hidden=true,3100);
}
function save(reset=false){
    let ok=false;
    try{ok=device.save(JSON.stringify(db),reset)}catch(e){}
    if(!ok){db=JSON.parse(device.load()||'null')||fresh();toast('Could not save. Check your storage and try again.');return false}
    return true;
}
const uid=()=>Date.now().toString(36)+Math.random().toString(36).slice(2,9);
const cat=id=>db.cats.find(c=>c.id===id);
function plan(c,m=month){
    const keys=Object.keys(c.plans).filter(k=>k<=m).sort();
    return c.plans[keys[keys.length-1]]||0;
}
const entries=()=>db.items.filter(i=>i.date.slice(0,7)===month).reverse().sort((a,b)=>b.date.localeCompare(a.date));
const sum=xs=>xs.reduce((s,x)=>s+x.amount,0);
function snapshot(){
    let items=entries(),spent=sum(items),budget=0,usage={};
    items.forEach(x=>usage[x.cat]=(usage[x.cat]||0)+x.amount);
    let cats=db.cats.map(c=>{
        const amount=plan(c),used=usage[c.id]||0;budget+=amount;
        return {c,amount,used};
    });
    return {items,spent,budget,cats,unplanned:cats.filter(x=>!x.amount).reduce((n,x)=>n+x.used,0)};
}
const btn=(a,label,cls='',aria='')=>`<button type="button" data-a="${a}" class="${cls}" ${aria?'aria-label="'+esc(aria)+'"':''}>${label}</button>`;
const link=(a,s)=>btn(a,s,'link');
const title=(s,a='')=>`<div class="heading"><h2>${s}</h2>${a}</div>`;
const sym=(i,k=glyphs[i])=>`<span class="sym" style="color:${colors[i]};background:${colors[i]}15">${icon(k,21)}</span>`;
const round=(a,k,t)=>btn(a,icon(k,21),'round',t);
function monthBar(){
    return `<div class="month">${round('prev','left','Previous month')}${btn('month',icon('date',17)+monthName(month),'monthname')}${month<current()?round('next','right','Next month'):'<span class="spacer"></span>'}</div>`;
}
function header(){
    const alarm=db.cats.some(c=>c.rem);
    return `<header>${tab==='home'?'<div class="brand">'+logo+'PisoPlan</div>':'<h1>'+({budgets:'Budgets',history:'History',more:'More'})[tab]+'</h1>'}${btn('alerts',icon('bell')+(alarm?'<i></i>':''),'round','Reminders')}</header>`;
}
function hero(s){
    let left=s.budget-s.spent,pct=s.budget?Math.round(s.spent/s.budget*100):0;
    const ring=`<div class="ring"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="42" stroke="#ffffff33"/><circle cx="50" cy="50" r="42" stroke="${left<0?'#ffbd9d':'#8ef1c9'}" stroke-linecap="round" stroke-dasharray="${Math.min(100,pct)*2.639} 265" transform="rotate(-90 50 50)"/></svg><b>${pct>999?'999+':pct}%</b><small>used</small></div>`;
    return `<div class="hero"><div class="heroTop"><div class="flex"><div>Total spent</div><strong style="font-size:${money(s.spent).length>10?'23':'34'}px">${money(s.spent)}</strong></div>${s.budget?ring:walletArt}</div>
    ${s.budget?`<div class="stats"><div>Monthly budget<b>${money(s.budget)}</b></div><div>${left<0?'Over budget':'Remaining'}<b style="color:${left<0?'#ffcfb2':'#9bf4d3'}">${money(Math.abs(left))}</b></div></div>`:
    (month===current()?btn('newbudget',icon('plus',18)+' Set a monthly budget','light'):btn('current','Return to this month','light'))}</div>`;
}
function progress(x){
    const {c,used,amount}=x,over=used>amount;
    const color=over?'#d44350':colors[c.style];
    return btn('budget:'+c.id,`<div class="row">${sym(c.style)}<div class="flex"><div class="row between"><b>${esc(c.name)} ${c.rem&&month===current()?icon('bell',14):''}</b><b class="num">${money(used)}</b></div><div class="bar"><div style="width:${Math.min(100,used/amount*100)}%;background:${color}"></div></div><div class="row between small"><span>Budget ${money(amount)}</span><span class="${over?'red':''}">${money(Math.abs(amount-used))} ${over?'over':'left'}</span></div></div></div>`,'line progress');
}
function tx(x){
    const c=cat(x.cat);
    return btn('item:'+x.id,`${sym(c.style)}<div class="flex"><b>${esc(x.note||c.name)}</b><small>${esc((x.note?c.name+' · ':'')+x.wallet)} · ${pretty(x.date)}</small></div><b class="num">−${money(x.amount)}</b>`,'line row');
}
function empty(k,h,p,a=''){
    return `<div class="empty">${sym(8,k)}<b>${h}</b><p>${p}</p>${a}</div>`;
}
function home(s){
    let active=s.cats.filter(x=>x.amount).sort((a,b)=>b.used/b.amount-a.used/a.amount);
    let other=s.cats.filter(x=>!x.amount&&x.used);
    return hero(s)+
    (active.length?title('Category budgets',link('tab:budgets','See all'))+'<div class="panel">'+active.slice(0,3).map(progress).join('')+'</div>':
    month===current()?title('Start a budget')+'<div class="starters">'+[0,1,3].map(i=>btn('budget:'+db.cats[i].id,sym(i)+esc(db.cats[i].name),'starter')).join('')+'</div>':'')+
    (other.length?btn('tab:budgets',money(s.unplanned)+' spent in categories without a budget '+icon('right',16),'notice'):'')+
    title('Recent expenses',s.items.length?link('tab:history','See all'):'')+
    (s.items.length?'<div class="panel">'+s.items.slice(0,5).map(tx).join('')+'</div>':empty('list','No expenses yet','Tap + to record a purchase.',link('add','Add expense')));
}
function budgets(s){
    const active=s.cats.filter(x=>x.amount),other=s.cats.filter(x=>!x.amount),now=month===current();
    return `<div class="panel intro"><small>Monthly allocation</small><strong>${money(s.budget)}</strong><p>${now?'Budgets repeat each month until you change them. Tap a category to set its amount and reminder.':'This is a past month. Edit recurring budgets in the current month.'}</p>${now?btn('newbudget',icon('plus',18)+' Set budget','primary'):link('current','Go to this month')}</div>`+
    (active.length?title('Planned')+'<div class="panel">'+active.map(progress).join('')+'</div>':'')+
    title('Without a budget',now?link('category','New category'):'')+'<div class="panel">'+other.map(({c,used})=>btn('budget:'+c.id,sym(c.style)+'<div class="flex"><b>'+esc(c.name)+'</b><small>'+money(used)+' spent</small></div>'+icon(now?'plus':'right',20),'row line')).join('')+'</div>';
}
function option(v,label,sel){return `<option value="${esc(v)}" ${sel===v?'selected':''}>${esc(label)}</option>`}
function historyPage(){
    return `<div class="fieldSearch">${icon('search',20)}<input id="query" type="search" placeholder="Search expenses" aria-label="Search expenses" value="${esc(query)}"></div><div class="pair"><select id="filter" aria-label="Category">${option('','All categories',filter)+db.cats.map(c=>option(c.id,c.name,filter)).join('')}</select><select id="walletFilter" aria-label="Payment source">${option('','All sources',wallet)+db.wallets.map(w=>option(w,w,wallet)).join('')}</select></div><div id="results"></div>`;
}
function results(){
    const xs=entries().filter(x=>(!filter||x.cat===filter)&&(!wallet||x.wallet===wallet)&&[cat(x.cat).name,x.note,x.wallet].join(' ').toLowerCase().includes(query.toLowerCase().trim()));
    $('#results').innerHTML=title(xs.length+' expense'+(xs.length===1?'':'s'),'<b>'+money(sum(xs))+'</b>')+
    (xs.length?'<div class="panel">'+xs.slice(0,limit).map(tx).join('')+'</div>'+(xs.length>limit?link('load','Show more'):''):empty('list','No matching expenses','Try another month or filter.',link('clear','Clear filters')));
}
function menu(a,k,t,d){
    return btn(a,sym(8,k)+'<div class="flex"><b>'+esc(t)+'</b><small>'+esc(d)+'</small></div>'+icon('right',18),'line row');
}
function more(){
    return title('Personalize')+'<div class="panel">'+menu('alerts','bell','Monthly reminders','Review dates and notifications')+menu('category','tag','Add a category',db.cats.length+' categories')+menu('source','wallet','Add a payment source','Use a bank name or wallet nickname')+'</div>'+
    title('Your data')+'<div class="panel">'+menu('backup','down','Save a backup','Export all records to a JSON file')+menu('restore','up','Restore a backup','Replace records from a saved file')+'</div><p class="privacy">'+icon('lock',15)+' Records stay on this device. Save a backup before uninstalling or clearing app data. Backup files are unencrypted, so keep them private.</p><center>PisoPlan 1.0 · Philippine peso (PHP)</center>';
}
function render(){
    let s=snapshot();
    const blocked=db.cats.some(c=>c.rem)&&!device.notifications();
    page.innerHTML=header()+(blocked?btn('enable','Notifications are off. Tap to enable reminders.','notice'):'')+(tab==='more'?'':monthBar())+({home,budgets,history:historyPage,more})[tab](s);
    if(tab==='history')results();
    nav.innerHTML=[['home','home','Home'],['budgets','pie','Budgets'],['add','plus','Add expense'],['history','list','History'],['more','more','More']].map(([a,k,t])=>a==='add'?btn('add',icon(k,30),'fab',t):btn('tab:'+a,icon(k,23)+t,'tab '+(tab===a?'active':''))).join('');
}
function clearFilters(){filter=wallet=query='';limit=60}
function go(t){closeSheet();clearFilters();tab=t;render();window.scrollTo(0,0)}
function openBudgets(){month=current();go('budgets')}
function refresh(){if(current()!==lastMonth){if(month===lastMonth)month=current();lastMonth=current()}render();if($('#alerts'))alerts()}
function goBack(){
    if(!shade.hidden){closeSheet();return true}
    if(tab!=='home'||month!==current()){month=current();go('home');return true}
    return false;
}
function modal(t,body,saveLabel,fn){
    $('#toast').hidden=true;
    if(shade.hidden)prevFocus=document.activeElement;
    page.setAttribute('inert','');nav.setAttribute('inert','');
    sheet.innerHTML=`<div class="sheetTop"><h2 id="sheetTitle">${t}</h2>${round('close','x','Close')}</div><form>${body}<div id="error" role="alert"></div>${saveLabel?'<button class="primary" type="submit">'+saveLabel+'</button>':''}</form>`;
    shade.hidden=false;document.body.classList.add('locked');sheet.scrollTop=0;
    sheet.querySelector('form').onsubmit=e=>{e.preventDefault();if(fn)fn()};
}
function closeSheet(){
    shade.hidden=true;sheet.innerHTML='';document.body.classList.remove('locked');restore=null;
    page.removeAttribute('inert');nav.removeAttribute('inert');
    if(prevFocus&&prevFocus.isConnected)prevFocus.focus({preventScroll:true});
}
function warn(s){$('#error').textContent=s;$('#error').scrollIntoView({block:'nearest'})}
function done(s){closeSheet();render();toast(s)}
function amountField(v,label){
    return `<label>${label}<span class="amount">₱<input inputmode="decimal" id="amount" autocomplete="off" maxlength="15" placeholder="0.00" value="${v?v/100:''}" aria-label="${label}"></span></label>`;
}
function choices(sel,extra=true){
    return `<div class="choices">${db.cats.map(c=>btn('pick:'+c.id,sym(c.style)+'<span>'+esc(c.name)+'</span>','choice '+(sel===c.id?'chosen':''))).join('')}${extra?btn('inline',sym(8,'plus')+'New','choice'):''}</div><div id="custom" hidden><label>New category<input id="customName" maxlength="28" placeholder="e.g. School"></label></div>`;
}
function newName(s,list){
    let name=s.trim().replace(/\s+/g,' ');
    if(!name||name.length>28){warn('Enter a name of 1 to 28 characters.');return ''}
    if(list.some(x=>x.toLowerCase()===name.toLowerCase())){warn('That name already exists.');return ''}
    return name;
}
function addCat(name){
    const c={id:uid(),name,style:8,plans:{},rem:null};db.cats.push(c);return c;
}
function selected(){
    const picked=sheet.querySelector('.chosen');
    if(!picked){warn('Choose a category.');return}
    if(picked.dataset.a==='inline'){
        const name=newName($('#customName').value,db.cats.map(c=>c.name));
        if(name)return addCat(name);
    }else return cat(picked.dataset.a.split(':')[1]);
}
function expense(id){
    const x=db.items.find(i=>i.id===id)||{amount:0,wallet:wallet||db.wallets[0],note:'',cat:filter||'',date:month===current()?today():month+'-01'};
    modal(id?'Edit expense':'Add expense',amountField(x.amount,'Amount')+'<label>Category</label>'+choices(x.cat)+
    `<div class="pair"><label>Date<input type="date" id="date" min="1900-01-01" max="${today()}" required value="${x.date}"></label>
    <label>Paid from<select id="source">${db.wallets.map(w=>option(w,w,x.wallet)).join('')}<option value="">+ New source</option></select></label></div>
    <label id="newSource" hidden>Payment source<input id="newWallet" placeholder="Bank or wallet name" maxlength="28"></label>
    <label>Note (optional)<input id="note" maxlength="90" placeholder="e.g. Weekly market trip" value="${esc(x.note)}"></label>`+
    (id?btn('delete:'+id,'Delete expense','danger'):''),id?'Save changes':'Save expense',()=>{
        let amount=readMoney($('#amount').value),d=$('#date').value,w=$('#source').value;
        if(!amount)return warn('Enter an amount from ₱0.01 to ₱999,999,999.99.');
        if(!d||d>today()||d<'1900-01-01')return warn('Select today or an earlier date.');
        if(!w){w=newName($('#newWallet').value,db.wallets);if(!w)return}
        const c=selected();if(!c)return;
        if(!db.wallets.includes(w))db.wallets.push(w);
        Object.assign(x,{id:id||uid(),date:d,amount,wallet:w,cat:c.id,note:$('#note').value.trim()});
        if(!id)db.items.push(x);
        if(!save())return;
        month=d.slice(0,7);clearFilters();
        if(!id&&tab!=='history')tab='home';
        done(id?'Expense updated':'Expense saved');window.scrollTo(0,0);
    });
}
function choiceBudget(){
    month=current();render();
    modal('Choose a category',choices('',false)+btn('categoryBudget','Add a category','secondary'));
    sheet.dataset.pickMode='budget';
}
function nextDate(rem){
    let d=new Date(),i=0,at;
    do {let y=d.getFullYear(),m=d.getMonth()+i++;at=new Date(y,m,Math.min(rem.day,new Date(y,m+1,0).getDate()),+rem.time.slice(0,2),+rem.time.slice(3))}while(at<=d);
    return format(at,{month:'short',day:'numeric',year:'numeric'})+' · '+at.toLocaleTimeString('en-US',{hour:'numeric',minute:'2-digit'});
}
function reminderFields(){
    const on=$('#rem').checked;
    $('#schedule').hidden=!on;
    const r={day:+$('#day').value,time:$('#time').value};
    $('#preview').textContent=r.time?'Next reminder · '+nextDate(r):'Choose a time';
}
function budget(id){
    const c=cat(id);
    if(month!==current()){go('history');filter=id;render();return}
    const a=plan(c),r=c.rem||{day:1,time:'09:00'};
    modal(a?'Edit budget':'Set budget',`<div class="category row">${sym(c.style)}<b>${esc(c.name)}</b></div>`+amountField(a,'Monthly allocation')+
    `<p>Applies from ${monthName(current())} onward. Past months stay the same.</p>
    <label class="toggle row">${icon('bell',21)}<b class="flex">Monthly reminder</b><input id="rem" type="checkbox" ${c.rem?'checked':''}></label>
    <div id="schedule"><div class="pair"><label>Day of month<select id="day">${Array.from({length:31},(_,i)=>option(i+1,'Day '+(i+1),r.day)).join('')}</select></label><label>Time<input id="time" type="time" value="${r.time}"></label></div><b id="preview"></b><p>Shorter months use their last day. Android may delay alerts to save battery.</p></div>`+
    (a?btn('remove:'+id,'Remove budget','danger'):''),'Save budget',()=>{
        const amount=readMoney($('#amount').value);
        if(!amount)return warn('Enter a monthly amount greater than zero, with up to two decimals.');
        const rem=$('#rem').checked?{day:+$('#day').value,time:$('#time').value}:null;
        if(rem&&!rem.time)return warn('Choose a reminder time.');
        c.plans[current()]=amount;c.rem=rem;
        if(!save())return;
        done(rem?'Budget and reminder saved':'Budget saved');
        if(rem&&!device.notifications())device.enable();
    });
    reminderFields();
}
function alerts(){
    const list=db.cats.filter(c=>c.rem);
    modal('Monthly reminders','<div id="alerts">'+
    (device.notifications()?'<p>Notifications are on. Tap a category to adjust its schedule.</p>'+link('test','Send a test notification'):btn('enable','Enable Android notifications','secondary'))+
    (list.length?list.sort((a,b)=>a.rem.day-b.rem.day||a.rem.time.localeCompare(b.rem.time)).map(c=>btn('alarm:'+c.id,sym(c.style)+'<div class="flex"><b>'+esc(c.name)+' · '+money(plan(c,current()))+'</b><small>Next · '+nextDate(c.rem)+'</small></div>'+icon('right',18),'row line')).join(''):'<p>Set a monthly budget and turn on its reminder to get an alert with the amount to set aside.</p>')+
    '<p>Reminders do not make payments or add expenses.</p>'+btn('newbudget','Set a budget or reminder','primary')+'</div>');
}
function createName(a){
    let source=a==='source';
    modal(source?'Add payment source':'New category',`<label>Name<input id="name" maxlength="28" placeholder="${source?'e.g. BPI':'e.g. School'}"></label>`+(source?'<p>Use a nickname only. Never enter bank credentials.</p>':''),source?'Add source':'Add category',()=>{
        let n=newName($('#name').value,source?db.wallets:db.cats.map(c=>c.name));if(!n)return;
        let c=source?db.wallets.push(n):addCat(n);
        if(!save())return;
        done(source?'Source added':'Category added');
        if(a==='categoryBudget')budget(c.id);
    });
}
function confirmAction(t,p,action,fn){
    modal(t,'<p>'+esc(p)+'</p>'+btn('close','Cancel','secondary'),action,fn);
}
function valid(d){
    const name=v=>typeof v==='string'&&v.trim().length&&v.length<=28;
    const id=v=>typeof v==='string'&&/^[a-z0-9]{1,32}$/.test(v);
    const amt=v=>Number.isSafeInteger(v)&&v>=0&&v<=99999999999;
    const uniq=a=>new Set(a).size===a.length;
    if(!d||d.version!==1||!Array.isArray(d.cats)||!Array.isArray(d.items)||!Array.isArray(d.wallets)||!d.wallets.length||!d.wallets.every(name)||!uniq(d.wallets))return false;
    const ids=d.cats.map(c=>c.id);
    if(!uniq(ids)||!uniq(d.cats.map(c=>c.name))||!defaults.every((n,i)=>d.cats[i]&&d.cats[i].name===n))return false;
    for(let c of d.cats){
        if(!id(c.id)||!name(c.name)||!Number.isInteger(c.style)||c.style<0||c.style>8||!c.plans||typeof c.plans!=='object'||Array.isArray(c.plans))return false;
        if(Object.keys(c.plans).some(k=>!/^\d{4}-(0[1-9]|1[0-2])$/.test(k)||k>current()||!amt(c.plans[k])))return false;
        let r=c.rem;if(r!==null&&(!plan(c,current())||!Number.isInteger(r.day)||r.day<1||r.day>31||typeof r.time!=='string'||!/^([01]\d|2[0-3]):[0-5]\d$/.test(r.time)))return false;
    }
    return uniq(d.items.map(x=>x.id))&&d.items.every(x=>id(x.id)&&ids.includes(x.cat)&&amt(x.amount)&&x.amount>0&&d.wallets.includes(x.wallet)&&typeof x.note==='string'&&x.note.length<=90&&typeof x.date==='string'&&local(date(x.date))===x.date&&x.date>='1900-01-01'&&x.date<=today());
}
function receiveBackup(raw){
    try{restore=JSON.parse(raw);if(!valid(restore))throw Error()}catch(e){restore=null;toast('This is not a valid PisoPlan backup.');return}
    confirmAction('Replace all records?','This backup contains '+restore.items.length+' expenses. Restoring it replaces all current expenses, budgets and reminders.','Restore and replace',()=>{
        db=restore;if(!save(true))return;
        month=current();go('home');toast('Backup restored');
        if(db.cats.some(c=>c.rem)&&!device.notifications())device.enable();
    });
}
function moveMonth(delta){
    let d=date(month+'-01');d.setMonth(d.getMonth()+delta);month=local(d).slice(0,7);limit=60;render();
}
document.addEventListener('click',e=>{
    if(e.target===shade)return closeSheet();
    let b=e.target.closest('[data-a]');if(!b)return;
    let [a,id]=b.dataset.a.split(':');
    if(a==='tab')go(id);
    else if(a==='close')closeSheet();
    else if(a==='prev'&&month>'1900-01')moveMonth(-1);
    else if(a==='next'&&month<current())moveMonth(1);
    else if(a==='month')modal('Choose month','<label>Month<input type="month" id="month" required min="1900-01" max="'+current()+'" value="'+month+'"></label>'+btn('current','This month','secondary'),'View month',()=>{
        const m=$('#month').value;if(!/^\d{4}-(0[1-9]|1[012])$/.test(m)||m>current()||m<'1900-01')return warn('Choose this month or an earlier month.');
        month=m;go(tab);
    });
    else if(a==='current'){month=current();go(tab)}
    else if(a==='add'||a==='item'){sheet.dataset.pickMode='expense';expense(id)}
    else if(a==='pick'||a==='inline'){
        if(sheet.dataset.pickMode==='budget')return budget(id);
        sheet.querySelectorAll('.choice').forEach(x=>x.classList.toggle('chosen',x===b));
        $('#custom').hidden=a!=='inline';if(a==='inline')$('#customName').focus();
    }
    else if(a==='delete')confirmAction('Delete expense?','This expense will be removed from your history and monthly total.','Delete expense',()=>{
        db.items=db.items.filter(x=>x.id!==id);if(save())done('Expense deleted');
    });
    else if(a==='remove')confirmAction('Remove budget?','This stops the recurring budget and its reminder. Your expenses and past months are kept.','Remove budget',()=>{
        const c=cat(id);c.plans[current()]=0;c.rem=null;if(save())done('Budget removed');
    });
    else if(a==='newbudget')choiceBudget();
    else if(a==='budget')budget(id);
    else if(a==='alarm'){month=current();render();budget(id)}
    else if(a==='alerts')alerts();
    else if(a==='test' && window.Piso)device.testAlert();
    else if(a==='enable')device.enable();
    else if(['category','categoryBudget','source'].includes(a))createName(a);
    else if(a==='clear'){clearFilters();render()}
    else if(a==='load'){limit+=60;results()}
    else if(a==='backup'){if(save())device.file(true)}
    else if(a==='restore')device.file(false);
});
document.addEventListener('input',e=>{if(e.target.id==='query'){query=e.target.value;limit=60;results()}});
document.addEventListener('change',e=>{
    const id=e.target.id;
    if(id==='filter'||id==='walletFilter'){filter=$('#filter').value;wallet=$('#walletFilter').value;limit=60;results()}
    if(id==='source')$('#newSource').hidden=!!e.target.value;
    if(['day','time','rem'].includes(id))reminderFields();
});
document.addEventListener('keydown',e=>{if(e.key==='Escape')goBack()});
setInterval(()=>{if(current()!==lastMonth)refresh()},60000);
render();
