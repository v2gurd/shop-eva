/* Username/password + security-question authentication (no SMS / OTP) */
const CUSTOMER_AUTH_URL='https://psvesfkxtmlnjyhphsfs.supabase.co/functions/v1/customer-username-auth';
const CUSTOMER_QUESTIONS={
  best_friend:'اسم اولین دوست صمیمی‌ات چه بود؟',
  first_phone:'اولین گوشی‌ات چه مدلی بود؟',
  birth_city:'در کدام شهر به دنیا آمدی؟',
  first_pet:'اسم اولین حیوان خانگی‌ات چه بود؟'
};
let TS_USER=null;
const me=()=>TS_USER?{id:TS_USER.id,kind:'username',name:TS_USER.user_metadata?.username||''}:null;
const ui=()=>{$('#ub').textContent=me()?'👤 حساب من':'ورود / ثبت‌نام'};

async function customerAuth(action,payload={}){
  const response=await fetch(CUSTOMER_AUTH_URL,{
    method:'POST',
    headers:{'Content-Type':'application/json','apikey':'sb_publishable_QClWgLVOmPGwPK_kTsL5UA_L0cNqJ4H'},
    body:JSON.stringify({action,...payload})
  });
  const result=await response.json().catch(()=>({}));
  if(!response.ok)throw new Error(result.error||result.message||'درخواست ناموفق بود');
  const session=result.session||result;
  if(session.access_token&&session.refresh_token){
    const {data,error}=await sb.auth.setSession({
      access_token:session.access_token,
      refresh_token:session.refresh_token
    });
    if(error)throw error;
    TS_USER=data.user||data.session?.user||null;
    ui();
  }
  return result;
}
async function initAuth(){
  const {data}=await sb.auth.getSession();
  TS_USER=data.session?.user||null;
  ui();
  sb.auth.onAuthStateChange((_event,session)=>{
    TS_USER=session?.user||null;
    ui();
  });
}
function acc(){
  const u=me();
  if(!u)return authM();
  M(`<h2>حساب من</h2>
    <p style="margin:8px 0">نام کاربری: <b dir="ltr">${E(u.name)}</b></p>
    <div class="row">
      <button class="btn" onclick="myOrders()">سفارش‌های من</button>
      <button class="btn l" onclick="myTickets()">تیکت‌های من</button>
      <button class="btn l" onclick="logout()">خروج از حساب</button>
    </div>`);
}
function authM(){
  M(`<h2>ورود به حساب</h2>
    <p style="color:var(--mu);margin:7px 0 12px">با نام کاربری و رمز عبور وارد شوید. ورود با پیامک فعال نیست.</p>
    <input class="f" id="authUsername" dir="ltr" autocomplete="username" maxlength="24" placeholder="نام کاربری">
    <input class="f" id="authPassword" dir="ltr" type="password" autocomplete="current-password" placeholder="رمز عبور">
    <button class="btn g" onclick="loginCustomer()">ورود</button>
    <div class="row" style="margin-top:12px">
      <button class="btn l s" onclick="signupM()">ساخت حساب جدید</button>
      <button class="btn l s" onclick="recoverM()">بازیابی رمز عبور</button>
    </div>`);
}
function signupM(){
  M(`<h2>ساخت حساب مشتری</h2>
    <p style="color:var(--mu);margin:7px 0 12px">رمز عبور باید حداقل ۱۲ کاراکتر و شامل حروف کوچک و بزرگ، عدد و نماد باشد.</p>
    <input class="f" id="suUsername" dir="ltr" autocomplete="username" maxlength="24" placeholder="نام کاربری انگلیسی">
    <input class="f" id="suPassword" dir="ltr" type="password" autocomplete="new-password" placeholder="رمز عبور قوی">
    <select class="f" id="suQuestion">
      <option value="">سؤال امنیتی را انتخاب کنید</option>
      <option value="best_friend">اسم اولین دوست صمیمی‌ات چه بود؟</option>
      <option value="first_phone">اولین گوشی‌ات چه مدلی بود؟</option>
      <option value="birth_city">در کدام شهر به دنیا آمدی؟</option>
      <option value="first_pet">اسم اولین حیوان خانگی‌ات چه بود؟</option>
    </select>
    <input class="f" id="suAnswer" maxlength="120" placeholder="پاسخ سؤال امنیتی">
    <button class="btn g" onclick="signupCustomer()">ساخت حساب</button>
    <button class="btn l s" style="margin-right:8px" onclick="authM()">بازگشت</button>`);
}
async function signupCustomer(){
  const username=$('#suUsername').value.trim().toLowerCase();
  const password=$('#suPassword').value;
  const question_key=$('#suQuestion').value;
  const answer=$('#suAnswer').value.trim();
  if(!/^[a-z0-9_]{3,24}$/.test(username))return toast('نام کاربری باید ۳ تا ۲۴ حرف انگلیسی، عدد یا _ باشد');
  if(password.length<12||!/[a-z]/.test(password)||!/[A-Z]/.test(password)||!/[0-9]/.test(password)||!/[^A-Za-z0-9]/.test(password))return toast('رمز باید حداقل ۱۲ کاراکتر و شامل حروف کوچک و بزرگ، عدد و نماد باشد');
  if(!question_key||!answer)return toast('سؤال امنیتی و پاسخ آن را وارد کنید');
  try{
    await customerAuth('signup',{username,password,question_key,answer});
    closeM();toast('حساب شما با موفقیت ساخته شد');
    if(sessionStorage.goCheckout){delete sessionStorage.goCheckout;checkout()}
    if(sessionStorage.ts_support_after_login){delete sessionStorage.ts_support_after_login;supportM()}
  }catch(e){toast(e.message||'ساخت حساب ناموفق بود')}
}
async function loginCustomer(){
  const username=$('#authUsername').value.trim().toLowerCase();
  const password=$('#authPassword').value;
  if(!username||!password)return toast('نام کاربری و رمز عبور را وارد کنید');
  try{
    await customerAuth('login',{username,password});
    closeM();toast('با موفقیت وارد شدید');
    if(sessionStorage.goCheckout){delete sessionStorage.goCheckout;checkout()}
    if(sessionStorage.ts_support_after_login){delete sessionStorage.ts_support_after_login;supportM()}
  }catch(e){toast(e.message||'ورود ناموفق بود')}
}
function recoverM(){
  M(`<h2>بازیابی رمز عبور</h2>
    <input class="f" id="reUsername" dir="ltr" maxlength="24" placeholder="نام کاربری">
    <button class="btn l" onclick="loadRecoveryQuestion()">نمایش سؤال امنیتی</button>
    <div id="recoveryFields" style="margin-top:12px"></div>
    <button class="btn l s" style="margin-top:10px" onclick="authM()">بازگشت</button>`);
}
async function loadRecoveryQuestion(){
  const username=$('#reUsername').value.trim().toLowerCase();
  if(!/^[a-z0-9_]{3,24}$/.test(username))return toast('نام کاربری معتبر وارد کنید');
  try{
    const result=await customerAuth('question',{username});
    const key=result.question_key||result.questionKey;
    const label=CUSTOMER_QUESTIONS[key];
    if(!label)throw new Error('سؤال امنیتی این حساب دریافت نشد');
    $('#recoveryFields').innerHTML=`
      <label class="lb">${E(label)}</label>
      <input class="f" id="reAnswer" maxlength="120" placeholder="پاسخ سؤال امنیتی">
      <input class="f" id="reNewPassword" type="password" dir="ltr" autocomplete="new-password" placeholder="رمز عبور جدید و قوی">
      <button class="btn g" onclick="recoverCustomer()">ثبت رمز جدید</button>`;
  }catch(e){toast(e.message||'دریافت سؤال ناموفق بود')}
}
async function recoverCustomer(){
  const username=$('#reUsername').value.trim().toLowerCase();
  const answer=$('#reAnswer')?.value.trim()||'';
  const new_password=$('#reNewPassword')?.value||'';
  if(!answer||!new_password)return toast('پاسخ سؤال و رمز جدید را وارد کنید');
  if(new_password.length<12||!/[a-z]/.test(new_password)||!/[A-Z]/.test(new_password)||!/[0-9]/.test(new_password)||!/[^A-Za-z0-9]/.test(new_password))return toast('رمز باید حداقل ۱۲ کاراکتر و شامل حروف کوچک و بزرگ، عدد و نماد باشد');
  try{
    await customerAuth('recover',{username,answer,new_password});
    closeM();toast('رمز عبور تغییر کرد و وارد حساب شدید');
    if(sessionStorage.goCheckout){delete sessionStorage.goCheckout;checkout()}
    if(sessionStorage.ts_support_after_login){delete sessionStorage.ts_support_after_login;supportM()}
  }catch(e){toast(e.message||'بازیابی رمز ناموفق بود')}
}
async function logout(){
  await sb.auth.signOut();
  TS_USER=null;ui();closeM();toast('از حساب خارج شدید');
}

/* Support tickets — stored in Supabase and tied to the signed-in customer. */
function supportM(){
  if(!TS_USER){sessionStorage.ts_support_after_login='1';authM();return}
  M(`<h2>ثبت تیکت پشتیبانی</h2>
    <p style="color:var(--mu);margin:6px 0 12px">پیام شما به‌صورت خصوصی برای پشتیبانی فروشگاه ثبت می‌شود.</p>
    <input class="f" id="ticketSubject" maxlength="120" placeholder="موضوع تیکت">
    <textarea class="f" id="ticketMessage" rows="5" maxlength="5000" placeholder="پیام و توضیحات خود را بنویسید..."></textarea>
    <button class="btn g" onclick="submitTicket()">ارسال تیکت</button>`)
}
async function submitTicket(){
  const subject=$('#ticketSubject').value.trim(),message=$('#ticketMessage').value.trim();
  if(subject.length<3)return toast('موضوع باید حداقل ۳ کاراکتر باشد');
  if(message.length<5)return toast('متن پیام کوتاه است');
  try{
    const {data:{session}}=await sb.auth.getSession();
    if(!session?.user)return toast('ابتدا وارد حساب کاربری شوید');
    const {error}=await sb.from('ts_support_tickets').insert({
      user_id:session.user.id,phone:'',subject,message
    });
    if(error)throw error;
    toast('تیکت با موفقیت ثبت شد');myTickets();
  }catch(e){toast('ثبت تیکت ناموفق بود: '+(e.message||'خطای سرور'))}
}
async function myTickets(){
  if(!TS_USER){sessionStorage.ts_support_after_login='1';authM();return}
  try{
    const {data,error}=await sb.from('ts_support_tickets').select('id,subject,message,status,admin_reply,created_at').eq('user_id',TS_USER.id).order('created_at',{ascending:false}).limit(30);
    if(error)throw error;
    const status={new:'در انتظار پاسخ',answered:'پاسخ داده شد',closed:'بسته شده'};
    M(`<h2>تیکت‌های من</h2><div style="margin-top:12px">
      ${(data||[]).map(t=>`<article style="border:1px solid var(--ln);border-radius:16px;padding:14px;margin:10px 0">
        <div style="display:flex;justify-content:space-between;gap:8px;flex-wrap:wrap"><b>${E(t.subject)}</b><small>${new Date(t.created_at).toLocaleString('fa-IR')}</small></div>
        <p style="white-space:pre-wrap;margin:8px 0">${E(t.message)}</p>
        <small style="color:var(--au2)">${status[t.status]||'در حال بررسی'}</small>
        ${t.admin_reply?`<div style="background:#f4f7fc;border-radius:12px;padding:12px;margin-top:10px"><b>پاسخ پشتیبانی</b><p style="white-space:pre-wrap">${E(t.admin_reply)}</p></div>`:''}
      </article>`).join('')||'<p style="color:var(--mu)">هنوز تیکتی ثبت نکرده‌اید.</p>'}
      <button class="btn g" onclick="supportM()">ثبت تیکت جدید</button></div>`);
  }catch(e){toast('دریافت تیکت‌ها ناموفق بود: '+(e.message||'خطای سرور'))}
}

function myOrders(){
  const u=me(),l=O.filter(o=>String(o.uid||'')==u.id).reverse();
  M(`<h2>سفارش‌های من</h2><div style="margin-top:12px">${l.map(o=>`<div class="pl"><div><b>${o.id}</b> <small>${o.date}</small><br><small>${E(o.status)} · ${pr(o.total)}</small></div></div>`).join('')||'<p style="color:var(--mu)">سفارشی در این مرورگر ثبت نشده است.</p>'}</div>`);
}
function checkout(){
  const u=me();
  if(!u){cartT(0);sessionStorage.goCheckout=1;toast('برای ثبت سفارش ابتدا وارد شوید');return authM()}
  checkout0();
  $('#cn1').value=u.name||'';
  /* Customer username is not a phone number: keep the delivery phone field empty. */
  $('#cp').value='';
}

initAuth().then(async()=>{
  shop();cartR();ui();
  try{
    const {data:siteLinks}=await sb.from('ts_site_settings').select('setting_key,setting_value').in('setting_key',['instagram_url','support_url']);
    const links=Object.fromEntries((siteLinks||[]).map(x=>[x.setting_key,x.setting_value]));
    if(links.instagram_url){const a=$('#instagramLink');a.href=links.instagram_url;a.style.display='inline-block'}
    if(links.support_url){const a=$('#supportLink');a.href=links.support_url;a.style.display='inline-block'}
  }catch(e){console.warn('Could not load store contact links',e)}
  if(me()&&sessionStorage.goCheckout){delete sessionStorage.goCheckout;checkout()}
  if(me()&&sessionStorage.ts_support_after_login){delete sessionStorage.ts_support_after_login;supportM()}
});
