const BASE = (import.meta.env.VITE_API_BASE_URL || '').replace(/\/$/, '')
export class ApiError extends Error { status:number; code?:string; requestId?:string; retryAfter?:string; constructor(message:string,status:number,code?:string,requestId?:string,retryAfter?:string){super(message);this.name='ApiError';this.status=status;this.code=code;this.requestId=requestId;this.retryAfter=retryAfter} }
export async function api<T>(path:string, options:{token?:string;json?:unknown;body?:BodyInit|null;headers?:HeadersInit;method?:string;signal?:AbortSignal}={}) {
  const h=new Headers(options.headers); h.set('Accept','application/json'); if(options.token)h.set('Authorization',`Bearer ${options.token}`)
  let body=options.body; if(options.json!==undefined){h.set('Content-Type','application/json');body=JSON.stringify(options.json)}
  if(!BASE)throw new ApiError('API address is not configured. Set VITE_API_BASE_URL and restart the web app.',0)
  let response:Response
  const controller=new AbortController(); const timer=setTimeout(()=>controller.abort(),190_000); const abort=()=>controller.abort(); options.signal?.addEventListener('abort',abort,{once:true})
  try { response=await fetch(`${BASE}${path}`,{method:options.method||'GET',headers:h,body,signal:controller.signal}) } catch(e) { if(e instanceof DOMException&&e.name==='AbortError'){if(options.signal?.aborted)throw e;throw new ApiError('This request took too long. Check your activity before retrying a chat or voice request.',0)} throw new ApiError('Unable to reach DravyaSetu. Check your connection and try again.',0) } finally {clearTimeout(timer);options.signal?.removeEventListener('abort',abort)}
  const text=await response.text(); let data:unknown=null; if(text){try{data=JSON.parse(text)}catch{data=text}}
  const payload=data as {error?:{message?:string;code?:string;request_id?:string}}|null; const rid=payload?.error?.request_id||response.headers.get('X-Request-Id')||undefined
  if(!response.ok){if(response.status===401&&options.token&&payload?.error?.code==='AUTH_REQUIRED')window.dispatchEvent(new Event('dravya:auth-expired'));throw new ApiError(payload?.error?.message||`Request failed (${response.status}).`,response.status,payload?.error?.code,rid,response.headers.get('Retry-After')||undefined)}
  return {data:data as T,requestId:response.headers.get('X-Request-Id')||undefined}
}
